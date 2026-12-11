{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "rstudio-pm.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "rstudio-pm.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "rstudio-pm.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "rstudio-pm.labels" -}}
helm.sh/chart: {{ include "rstudio-pm.chart" . }}
{{ include "rstudio-pm.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "rstudio-pm.selectorLabels" -}}
app.kubernetes.io/name: {{ include "rstudio-pm.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- /*
  Whether Chronicle is enabled and sends to a separate Chronicle server. Renders "true" or nothing.
*/ -}}
{{- define "rstudio-pm.chronicle.remoteServer" -}}
  {{- $enabled := dig "Chronicle" "Enabled" false .Values.config | toString | lower }}
  {{- if and (has $enabled (list "true" "1" "yes" "on")) .Values.chronicle.remoteServer.enabled }}true{{- end }}
{{- end -}}

{{- /*
  The contents of chronicle-local.gcfg, as YAML: chronicle.localConfig, over the settings that send to a separate
  Chronicle server when that applies. Renders "{}" when there is nothing to write.

  Only [Server] is needed to stop the pod storing data. Package Manager still writes [LocalStorage], and [S3Storage]
  when S3 is configured, to the config it generates, but Chronicle opens its stores only when it runs its server, so
  with Server.Enabled=false it reads neither section.
*/ -}}
{{- define "rstudio-pm.chronicle.localConfig" -}}
  {{- $localConfig := deepCopy (.Values.chronicle.localConfig | default dict) }}
  {{- if include "rstudio-pm.chronicle.remoteServer" . }}
    {{- $address := .Values.chronicle.remoteServer.address | default (printf "http://posit-chronicle.%s.svc.cluster.local" .Release.Namespace) }}
    {{- $localConfig = mergeOverwrite (dict "Server" (dict "Enabled" false "Address" $address)) $localConfig }}
  {{- end }}
  {{- toYaml $localConfig }}
{{- end -}}

{{- define "rstudio-pm.config" -}}
{{/* generate the configuration, setting remote licensing if applicable */}}
{{- $overrideDict := .Values.config | deepCopy }}
{{- if .Values.license.server }}
  {{- $licenseParam := dict "LicenseType" "remote" }}
  {{- $licenseServerConf := dict "Licensing" $licenseParam }}
  {{- $overrideDict = mergeOverwrite $overrideDict $licenseServerConf }}
{{- end }}
{{- range $section,$keys := $overrideDict -}}
[{{ $section }}]
  {{- range $key, $val := $keys }}
    {{- if kindIs "slice" $val }}
      {{- range $eachval := $val }}
{{ $key }} = {{ $eachval }}
      {{- end }}
    {{- else }}
{{ $key }} = {{ $val }}
    {{- end }}
  {{- end }}

{{ end }}
{{- end -}}

{{- define "rstudio-pm.pod.annotations" -}}
{{- range $key,$value := $.Values.pod.annotations -}}
{{ $key }}: {{ $value | quote }}
{{ end }}
{{- end -}}

{{/*
Create the name of the ServiceAccount
*/}}
{{- define "rstudio-pm.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
    {{ default (include "rstudio-pm.fullname" .) .Values.serviceAccount.name }}
{{- else -}}
    {{ default "default" .Values.serviceAccount.name }}
{{- end -}}
{{- end -}}
