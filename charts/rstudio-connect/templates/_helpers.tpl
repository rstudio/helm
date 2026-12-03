{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "rstudio-connect.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "rstudio-connect.fullname" -}}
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
{{- define "rstudio-connect.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "rstudio-connect.labels" -}}
helm.sh/chart: {{ include "rstudio-connect.chart" . }}
{{ include "rstudio-connect.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- include "rstudio-connect.commonLabels" . }}
{{- end }}

{{/*
Labels from .Values.commonLabels, one "key: value" per line.
Fails if commonLabels sets a label the chart sets itself: a duplicate key is invalid YAML, and on the
pod template it can stop the pod labels from matching the Deployment selector.
Fails if a value is not a quoted string, or is not a valid Kubernetes label value.
*/}}
{{- define "rstudio-connect.commonLabels" -}}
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
{{- define "rstudio-connect.selectorLabels" -}}
app.kubernetes.io/name: {{ include "rstudio-connect.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
  Whether off-host execution is enabled (via launcher or direct Kubernetes runner).
  Returns "true" or empty string (for use in conditionals).
*/}}
{{- define "rstudio-connect.oheEnabled" -}}
{{- if or .Values.launcher.enabled .Values.backends.kubernetes.enabled -}}true{{- end -}}
{{- end -}}

{{/*
  Generate the configuration
    - set remote licensing if applicable
    - set launcher parameters if applicable
    - set backends.kubernetes parameters if applicable
*/}}
{{- define "rstudio-connect.config" -}}
  {{- $configCopy := deepCopy .Values.config }}
  {{- $defaultConfig := dict }}
  {{- /* default launcher configuration */}}
  {{- if .Values.launcher.enabled }}
    {{- $namespace := default $.Release.Namespace .Values.launcher.namespace }}
    {{- $launcherSettingsDict := dict "Enabled" ("true") "Kubernetes" ("true") "KubernetesNamespace" ($namespace) "KubernetesProfilesConfig" ("/etc/rstudio-connect/launcher/launcher.kubernetes.profiles.conf") }}
    {{- if and (or .Values.sharedStorage.create .Values.sharedStorage.mount) .Values.sharedStorage.mountContent }}
      {{- $dataDirPVCName := default (print (include "rstudio-connect.fullname" .) "-shared-storage" ) .Values.sharedStorage.name }}
      {{- $_ := set $launcherSettingsDict "DataDirPVCName" $dataDirPVCName }}
    {{- end }}
    {{- if .Values.launcher.useTemplates }}
      {{- $_ := set $launcherSettingsDict "KubernetesUseTemplates" "true" }}
      {{- $_ = set $launcherSettingsDict "ScratchPath" (default "/var/lib/rstudio-connect-launcher" .Values.config.Launcher.KubernetesScratchPath) }}
    {{- else }}
      {{- $_ := set $launcherSettingsDict "KubernetesUseTemplates" "false" }}
    {{- end }}
    {{- $launcherDict := dict "Launcher" ( $launcherSettingsDict ) }}
    {{- $defaultConfig = merge $defaultConfig $launcherDict }}
  {{- end }}
  {{- /* declarative execution environments configuration */}}
  {{- if .Values.executionEnvironments }}
    {{- $eeDict := dict "ExecutionEnvironments" (dict "ConfigFilePath" "/etc/rstudio-connect/execution-environments/environments.yaml") }}
    {{- $defaultConfig = merge $defaultConfig $eeDict }}
  {{- end }}
  {{- if .Values.backends.kubernetes.enabled }}
    {{- $namespace := default $.Release.Namespace .Values.backends.kubernetes.namespace }}
    {{- $kubernetesSettingsDict := dict "Enabled" ("true") "Namespace" ($namespace) }}
    {{- if and (or .Values.sharedStorage.create .Values.sharedStorage.mount) .Values.sharedStorage.mountContent }}
      {{- $dataDirPVCName := default (print (include "rstudio-connect.fullname" .) "-shared-storage" ) .Values.sharedStorage.name }}
      {{- $_ := set $kubernetesSettingsDict "DataDirPVCName" $dataDirPVCName }}
      {{- /* pass the shared storage subPath so content pods reference the same
             location the Connect server mounts (rstudio/helm#916) */}}
      {{- if .Values.sharedStorage.subPath }}
        {{- $_ := set $kubernetesSettingsDict "DataDirPVCSubPath" .Values.sharedStorage.subPath }}
      {{- end }}
    {{- end }}
    {{- $_ := set $kubernetesSettingsDict "DefaultResourceJobBase" (default "/etc/rstudio-connect/job.yaml" (dig "Kubernetes" "DefaultResourceJobBase" "" .Values.config)) }}
    {{- if include "rstudio-connect.serviceBaseEnabled" . }}
      {{- $_ := set $kubernetesSettingsDict "DefaultResourceServiceBase" (default "/etc/rstudio-connect/service.yaml" (dig "Kubernetes" "DefaultResourceServiceBase" "" .Values.config)) }}
    {{- end }}
    {{- /* When the default init container is enabled, default ConnectRuntimeDir to
           the runtime mount path. This default MUST match the $runtimeDir default
           in rstudio-connect.jobBase, which derives the content container's
           mountPath from this same value so the config and mount cannot diverge. */}}
    {{- if and .Values.backends.kubernetes.defaultInitContainer.enabled (not (dig "Kubernetes" "ConnectRuntimeDir" "" .Values.config)) }}
      {{- $_ := set $kubernetesSettingsDict "ConnectRuntimeDir" "/opt/rstudio-connect-runtime" }}
    {{- end }}
    {{- $kubernetesDict := dict "Kubernetes" ( $kubernetesSettingsDict ) }}
    {{- $defaultConfig = merge $defaultConfig $kubernetesDict }}
  {{- end }}
  {{- /* default licensing configuration */}}
  {{- if .Values.license.server }}
    {{- $licenseDict := dict "Licensing" ( dict "LicenseType" ("Remote") ) }}
    {{- $defaultConfig = merge $defaultConfig $licenseDict }}
  {{- end }}
  {{- /* default metrics / prometheus configuration */}}
  {{- if .Values.prometheus.enabled }}
    {{- $defaultConfig = merge $defaultConfig (dict "Metrics" ( dict "PrometheusListen" (print ":" .Values.prometheus.port )))}}
  {{- end }}
  {{- /* remove empty DefaultResource*Base keys so they don't overwrite chart defaults */}}
  {{- if hasKey $configCopy "Kubernetes" }}
    {{- if not (dig "Kubernetes" "DefaultResourceJobBase" "" $configCopy) }}
      {{- $_ := unset (index $configCopy "Kubernetes") "DefaultResourceJobBase" }}
    {{- end }}
    {{- if not (dig "Kubernetes" "DefaultResourceServiceBase" "" $configCopy) }}
      {{- $_ := unset (index $configCopy "Kubernetes") "DefaultResourceServiceBase" }}
    {{- end }}
    {{- /* drop an empty/null ConnectRuntimeDir so the injected default applies and
           the rendered gcfg value stays aligned with the content container mount */}}
    {{- if not (dig "Kubernetes" "ConnectRuntimeDir" "" $configCopy) }}
      {{- $_ := unset (index $configCopy "Kubernetes") "ConnectRuntimeDir" }}
    {{- end }}
  {{- end }}
  {{- include "rstudio-library.config.gcfg" ( mergeOverwrite $defaultConfig $configCopy ) }}
{{- end -}}

{{- define "rstudio-connect.pod.annotations" -}}
{{- range $key,$value := $.Values.pod.annotations -}}
{{ $key }}: {{ $value | quote }}
{{ end }}
{{- end -}}

{{/*
  Build the job resource base for the direct Kubernetes runner.
  Starts with the user-provided defaultResourceJobBase (or empty dict),
  then adds the init container, content container, and shared volume
  when defaultInitContainer.enabled is true.
*/}}
{{/*
Whether Connect gets a content Service base (service.yaml). It is needed when
defaultResourceServiceBase is set, and also when commonLabels is set, so that
content Services get the labels.
*/}}
{{- define "rstudio-connect.serviceBaseEnabled" -}}
{{- if or .Values.backends.kubernetes.defaultResourceServiceBase .Values.commonLabels -}}true{{- end -}}
{{- end -}}

{{- define "rstudio-connect.jobBase" -}}
  {{- $jobBase := deepCopy (default (dict) .Values.backends.kubernetes.defaultResourceJobBase) }}
  {{- /* ensure top-level fields */}}
  {{- if not (hasKey $jobBase "apiVersion") }}
    {{- $_ := set $jobBase "apiVersion" "batch/v1" }}
  {{- end }}
  {{- if not (hasKey $jobBase "kind") }}
    {{- $_ := set $jobBase "kind" "Job" }}
  {{- else if ne $jobBase.kind "Job" }}
    {{- fail (printf "\n\nbackends.kubernetes.defaultResourceJobBase.kind must be \"Job\", got \"%s\"." $jobBase.kind) }}
  {{- end }}
  {{- if .Values.backends.kubernetes.defaultInitContainer.enabled }}
    {{- /* build init container image tag */}}
    {{- $defaultVersion := .Values.versionOverride | default $.Chart.AppVersion }}
    {{- $tag := .Values.backends.kubernetes.defaultInitContainer.tag | default $defaultVersion }}
    {{- $image := printf "%s:%s" .Values.backends.kubernetes.defaultInitContainer.repository $tag }}
    {{- /* build the init container */}}
    {{- $initVolumeMount := dict "name" "rsc-volume" "mountPath" "/mnt/rstudio-connect-runtime/" }}
    {{- $initContainer := dict "name" "connect-content-init" "image" $image "volumeMounts" (list $initVolumeMount) }}
    {{- if .Values.backends.kubernetes.defaultInitContainer.imagePullPolicy }}
      {{- $_ := set $initContainer "imagePullPolicy" .Values.backends.kubernetes.defaultInitContainer.imagePullPolicy }}
    {{- end }}
    {{- if .Values.backends.kubernetes.defaultInitContainer.resources }}
      {{- $_ := set $initContainer "resources" .Values.backends.kubernetes.defaultInitContainer.resources }}
    {{- end }}
    {{- if .Values.backends.kubernetes.defaultInitContainer.securityContext }}
      {{- $_ := set $initContainer "securityContext" .Values.backends.kubernetes.defaultInitContainer.securityContext }}
    {{- end }}
    {{- /* build the content container */}}
    {{- /* The content container mounts the runtime volume at ConnectRuntimeDir,
           where Connect expects to find the runtime components. Derive the
           mountPath from the resolved config value so the two can never diverge.
           The default here MUST match the ConnectRuntimeDir default injected in
           rstudio-connect.config. */}}
    {{- /* default handles empty/null overrides (dig only fills in a missing key),
           so config.Kubernetes.ConnectRuntimeDir: "" still falls back here. */}}
    {{- $runtimeDir := default "/opt/rstudio-connect-runtime" (dig "Kubernetes" "ConnectRuntimeDir" "" .Values.config) }}
    {{- $contentVolumeMount := dict "name" "rsc-volume" "mountPath" $runtimeDir }}
    {{- $contentContainer := dict "name" "connect-content" "volumeMounts" (list $contentVolumeMount) }}
    {{- /* build the shared volume */}}
    {{- $rscVolume := dict "name" "rsc-volume" "emptyDir" (dict) }}
    {{- /* ensure spec.template.spec exists */}}
    {{- if not (hasKey $jobBase "spec") }}
      {{- $_ := set $jobBase "spec" (dict) }}
    {{- end }}
    {{- if not (hasKey $jobBase.spec "template") }}
      {{- $_ := set $jobBase.spec "template" (dict) }}
    {{- end }}
    {{- if not (hasKey $jobBase.spec.template "spec") }}
      {{- $_ := set $jobBase.spec.template "spec" (dict) }}
    {{- end }}
    {{- $podSpec := $jobBase.spec.template.spec }}
    {{- /* add init container if not already present */}}
    {{- $existingInits := default list $podSpec.initContainers }}
    {{- $hasInit := false }}
    {{- range $existingInits }}
      {{- if eq .name "connect-content-init" }}
        {{- if not (hasKey . "image") }}
          {{- $_ := set . "image" $image }}
        {{- end }}
        {{- $hasInit = true }}
        {{- if and (not (hasKey . "imagePullPolicy")) $.Values.backends.kubernetes.defaultInitContainer.imagePullPolicy }}
          {{- $_ := set . "imagePullPolicy" $.Values.backends.kubernetes.defaultInitContainer.imagePullPolicy }}
        {{- end }}
        {{- if and (not (hasKey . "resources")) $.Values.backends.kubernetes.defaultInitContainer.resources }}
          {{- $_ := set . "resources" $.Values.backends.kubernetes.defaultInitContainer.resources }}
        {{- end }}
        {{- if and (not (hasKey . "securityContext")) $.Values.backends.kubernetes.defaultInitContainer.securityContext }}
          {{- $_ := set . "securityContext" $.Values.backends.kubernetes.defaultInitContainer.securityContext }}
        {{- end }}
        {{- $mounts := default list .volumeMounts }}
        {{- $hasMount := false }}
        {{- range $mounts }}
          {{- if and (eq .name "rsc-volume") (eq .mountPath "/mnt/rstudio-connect-runtime/") }}
            {{- $hasMount = true }}
          {{- else if eq .mountPath "/mnt/rstudio-connect-runtime/" }}
            {{- fail "backends.kubernetes.defaultResourceJobBase: connect-content-init container has a volumeMount at /mnt/rstudio-connect-runtime/ using a volume other than rsc-volume. This mountPath is reserved for the runtime volume." }}
          {{- end }}
        {{- end }}
        {{- if not $hasMount }}
          {{- $_ := set . "volumeMounts" (append $mounts $initVolumeMount) }}
        {{- end }}
      {{- end }}
    {{- end }}
    {{- if not $hasInit }}
      {{- $_ := set $podSpec "initContainers" (append $existingInits $initContainer) }}
    {{- else }}
      {{- $_ := set $podSpec "initContainers" $existingInits }}
    {{- end }}
    {{- /* add content container if not already present, or ensure volume mount if it is */}}
    {{- $existingContainers := default list $podSpec.containers }}
    {{- $hasContent := false }}
    {{- range $existingContainers }}
      {{- if eq .name "connect-content" }}
        {{- $hasContent = true }}
        {{- $mounts := default list .volumeMounts }}
        {{- $hasMount := false }}
        {{- range $mounts }}
          {{- if and (eq .name "rsc-volume") (eq .mountPath $runtimeDir) }}
            {{- $hasMount = true }}
          {{- else if eq .mountPath $runtimeDir }}
            {{- fail (printf "backends.kubernetes.defaultResourceJobBase: connect-content container has a volumeMount at %s using a volume other than rsc-volume. This mountPath is reserved for the runtime volume (ConnectRuntimeDir) shared with the init container." $runtimeDir) }}
          {{- else if eq .mountPath "/opt/rstudio-connect" }}
            {{- fail "backends.kubernetes.defaultResourceJobBase: connect-content container has a volumeMount at /opt/rstudio-connect. This is the Connect installation and content bind-mount root (/opt/rstudio-connect/mnt/app) and must not be mounted over." }}
          {{- end }}
        {{- end }}
        {{- if not $hasMount }}
          {{- $_ := set . "volumeMounts" (append $mounts $contentVolumeMount) }}
        {{- end }}
      {{- end }}
    {{- end }}
    {{- if not $hasContent }}
      {{- $_ := set $podSpec "containers" (append $existingContainers $contentContainer) }}
    {{- end }}
    {{- /* add rsc-volume if not already present */}}
    {{- $existingVolumes := default list $podSpec.volumes }}
    {{- $hasVolume := false }}
    {{- range $existingVolumes }}
      {{- if eq .name "rsc-volume" }}
        {{- $hasVolume = true }}
      {{- end }}
    {{- end }}
    {{- if not $hasVolume }}
      {{- $_ := set $podSpec "volumes" (append $existingVolumes $rscVolume) }}
    {{- end }}
  {{- end }}
  {{- /* Content jobs and their pods also get commonLabels. Labels in defaultResourceJobBase win. */}}
  {{- $commonLabels := fromYaml (include "rstudio-connect.commonLabels" .) }}
  {{- if $commonLabels }}
    {{- $jobMeta := default (dict) $jobBase.metadata }}
    {{- $_ := set $jobMeta "labels" (merge (default (dict) $jobMeta.labels) $commonLabels) }}
    {{- $_ := set $jobBase "metadata" $jobMeta }}
    {{- $spec := default (dict) $jobBase.spec }}
    {{- $template := default (dict) $spec.template }}
    {{- $podMeta := default (dict) $template.metadata }}
    {{- $_ := set $podMeta "labels" (merge (default (dict) $podMeta.labels) $commonLabels) }}
    {{- $_ := set $template "metadata" $podMeta }}
    {{- $_ := set $spec "template" $template }}
    {{- $_ := set $jobBase "spec" $spec }}
  {{- end }}
  {{- toYaml $jobBase }}
{{- end -}}
