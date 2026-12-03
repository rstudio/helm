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
{{- include "rstudio-pm.commonLabels" . }}
{{- end }}

{{/*
Labels from .Values.commonLabels, one "key: value" per line.
Fails if commonLabels sets a label the chart sets itself: a duplicate key is invalid YAML, and on the
pod template it can stop the pod labels from matching the Deployment selector.
Fails if a value is not a quoted string, or is not a valid Kubernetes label value.
*/}}
{{- define "rstudio-pm.commonLabels" -}}
{{- $reserved := list "app.kubernetes.io/name" "app.kubernetes.io/instance" "app.kubernetes.io/version" "app.kubernetes.io/managed-by" "helm.sh/chart" }}
{{- range $key, $value := .Values.commonLabels }}
{{- if has $key $reserved }}
{{- fail (printf "\n\ncommonLabels cannot set %q, because the chart sets this label itself." $key) }}
{{- end }}
{{- /* Kubernetes label key: optional DNS subdomain prefix (253 characters or fewer) and "/", then a name of 1 to 63 characters. */}}
{{- $parts := splitList "/" $key }}
{{- $name := last $parts }}
{{- $badKey := or (gt (len $parts) 2) (gt (len $name) 63) (not (regexMatch "^[A-Za-z0-9]([-A-Za-z0-9_.]*[A-Za-z0-9])?$" $name)) }}
{{- if eq (len $parts) 2 }}
{{- $prefix := first $parts }}
{{- $badKey = or $badKey (gt (len $prefix) 253) (not (regexMatch "^[a-z0-9]([-a-z0-9]*[a-z0-9])?(\\.[a-z0-9]([-a-z0-9]*[a-z0-9])?)*$" $prefix)) }}
{{- end }}
{{- if $badKey }}
{{- fail (printf "\n\ncommonLabels key %q is not a valid label key. Use an optional DNS prefix and /, then a name of 63 characters or fewer: letters, numbers, -, _, and ., starting and ending with a letter or number." $key) }}
{{- end }}
{{- /* Helm parses values before the chart sees them (0012345 becomes 5349, yes becomes true), so only quoted strings are safe. */}}
{{- if not (kindIs "string" $value) }}
{{- fail (printf "\n\ncommonLabels.%s must be a quoted string, for example %s: \"1234\". Unquoted numbers and words like yes can change when Helm reads them." $key $key) }}
{{- end }}
{{- if or (gt (len $value) 63) (not (regexMatch "^(([A-Za-z0-9][-A-Za-z0-9_.]*)?[A-Za-z0-9])?$" $value)) }}
{{- fail (printf "\n\ncommonLabels.%s value %q is not a valid label value. Use 63 characters or fewer: letters, numbers, -, _, and ., starting and ending with a letter or number." $key $value) }}
{{- end }}
{{ $key }}: {{ $value | quote }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "rstudio-pm.selectorLabels" -}}
app.kubernetes.io/name: {{ include "rstudio-pm.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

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
