{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "rstudio-workbench.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "rstudio-workbench.fullname" -}}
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
Returns "true" when the SSSD daemon should actually run: sssd.enabled=true and pod.runAsRoot=true.
SSSD cannot run as a non-root process, so the flag is silently ignored for non-root deployments.
*/}}
{{- define "rstudio-workbench.sssd.active" -}}
{{- $sssd := mergeOverwrite (dict "enabled" true) (deepCopy (default (dict) .Values.config.sssd)) -}}
{{- if and $sssd.enabled .Values.pod.runAsRoot -}}
true
{{- end -}}
{{- end -}}

{{/*
supervisord program definition that starts the bundled SSSD daemon.
Rendered into the user-provisioning startup ConfigMap when sssd is active.
*/}}
{{- define "rstudio-workbench.sssd.program" -}}
[program:sssd]
{{- /* SSSD ignores its config unless it is root:root mode 0600, but the mounted secret arrives
       owned by a non-root group. Copy it into place with the right owner and permissions right
       before starting the daemon (this runs as root, since sssd only runs in a root pod). */}}
command=/bin/bash -c 'mkdir -p /etc/sssd/conf.d && for f in /mnt/user-provisioning/*; do [ -e "$f" ] && install -m 0600 "$f" /etc/sssd/conf.d/; done; exec /usr/sbin/sssd -i -c /etc/sssd/sssd.conf --logger=stderr'
autorestart=false
numprocs=1
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stdout_logfile_backups=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
stderr_logfile_backups=0
{{- end -}}

{{- define "rstudio-workbench.containers" -}}
{{- $useNewerOverrides := and (not (hasKey .Values.config.server "launcher.kubernetes.profiles.conf")) (not .Values.launcher.useTemplates) }}
{{- $sssd := mergeOverwrite (dict "enabled" true "conf" (dict)) (deepCopy (default (dict) .Values.config.sssd)) }}
{{- /* When running as non-root, secret files must be group-readable (0640) because Kubernetes mounts
       them as root-owned and the non-root process accesses them via fsGroup group membership.
       Root deployments keep the tighter 0600 default. */ -}}
{{- $secretMode := $.Values.config.defaultMode.secret -}}
{{- if not $.Values.pod.runAsRoot -}}
  {{- $secretMode = 416 -}}{{/* octal 0640 */}}
{{- end }}
containers:
- name: rstudio
  {{- $defaultVersion := .Values.versionOverride | default $.Chart.AppVersion }}
  {{- $imageTag := .Values.image.tag | default (printf "%s-%s" $defaultVersion .Values.image.os )}}
  image: "{{ .Values.image.repository }}:{{ $imageTag }}"
  {{- with .Values.pod.lifecycle }}
  lifecycle:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  env:
  {{- if .Values.diagnostics.enabled }}
  - name: DIAGNOSTIC_DIR
    value: "{{ .Values.diagnostics.directory }}"
  - name: DIAGNOSTIC_ONLY
    value: "true"
  - name: DIAGNOSTIC_ENABLE
    value: "true"
  {{- end }}
  {{- if not .Values.launcher.kubernetesHealthCheck.enabled }}
  - name: RSTUDIO_LAUNCHER_STARTUP_HEALTH_CHECK
    value: disabled
  {{- end }}
  {{- if .Values.launcher.kubernetesHealthCheck.enabled }}
  - name: RSTUDIO_LAUNCHER_STARTUP_HEALTH_CHECK_ARGS
    value: "{{ join " " .Values.launcher.kubernetesHealthCheck.extraCurlArgs }}"
  {{- end }}
  - name: RSTUDIO_LAUNCHER_NAMESPACE
    value: "{{ default $.Release.Namespace .Values.launcher.namespace }}"
  {{- include "rstudio-library.license-env" (dict "license" ( .Values.license ) "product" ("rstudio-workbench") "envVarPrefix" ("RSW") "fullName" (include "rstudio-workbench.fullname" .)) | nindent 2 }}
  - name: RSW_LAUNCHER
    value: "{{ .Values.launcher.enabled }}"
  {{- if .Values.userCreate }}
  - name: RSW_TESTUSER
    value: "{{ .Values.userName }}"
  - name: RSW_TESTUSER_UID
    value: "{{ .Values.userUid }}"
  {{- if .Values.userPassword.existingSecret }}
  - name: RSW_TESTUSER_PASSWD
    valueFrom:
      secretKeyRef:
        key: password
        name: {{ .Values.userPassword.existingSecret }}
  {{- else if .Values.userPassword.value }}
  - name: RSW_TESTUSER_PASSWD
    value: {{ .Values.userPassword.value }}
  {{- end }}
  {{- else }}
  - name: RSW_TESTUSER
    value: ""
  {{- end }}
  {{- if or (gt (int .Values.replicas) 1) .Values.loadBalancer.forceEnabled }}
  - name: RSW_LOAD_BALANCING
    value: "true"
  {{- end }}
  - name: XDG_CONFIG_DIRS
    value: "{{ template "rstudio-workbench.xdg-config-dirs" .}}"
  {{- if .Values.pod.env }}
  {{- toYaml .Values.pod.env | nindent 2 }}
  {{- end }}
  {{- with .Values.command }}
  command:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.args }}
  args:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  imagePullPolicy: "{{ .Values.image.imagePullPolicy }}"
  ports:
  - containerPort: {{ .Values.pod.port }}
    name: http
  {{- if and .Values.prometheus.enabled (not .Values.prometheus.legacy) }}
  - containerPort: {{ .Values.prometheus.port }}
    name: metrics
  {{- end}}
  securityContext:
    {{- toYaml .Values.securityContext | nindent 4 }}
  volumeMounts:
    {{- if or .Values.sharedStorage.create .Values.sharedStorage.mount }}
    - name: rstudio-shared-storage
      mountPath: "{{ .Values.sharedStorage.path }}"
      {{- if .Values.sharedStorage.subPath }}
      subPath: "{{ .Values.sharedStorage.subPath }}"
      {{- end }}
    {{- end }}
    {{- if or .Values.homeStorage.create .Values.homeStorage.mount }}
    - name: rstudio-home-storage
      mountPath: "{{ .Values.homeStorage.path }}"
      {{- if .Values.homeStorage.subPath }}
      subPath: "{{ .Values.homeStorage.subPath }}"
      {{- end }}
    {{- end }}
    - name: rstudio-prestart
      mountPath: "/scripts/"
    - name: rstudio-config
      mountPath: "/mnt/configmap/rstudio/"
    - name: rstudio-session-config
      mountPath: "/mnt/session-configmap/rstudio/"
    {{- if hasKey .Values.config.session "pip.conf" }}
    - name: rstudio-session-config
      mountPath: "/etc/pip.conf"
      subPath: "pip.conf"
    {{- end }}
    {{- if .Values.config.sessionSecret }}
    - name: rstudio-session-secret
      mountPath: {{ .Values.session.defaultSecretMountPath }}
    {{- end }}
    {{- /* Mount rstudio-secret volume when any secret content needs to be available in the pod.
           This includes both existingSecret references AND direct .value settings for launcherPem and secureCookieKey. */ -}}
    {{- /* Also mount in rootless mode: the rootless launcher.conf default points
           secure-cookie-key-file at /mnt/secret-configmap/rstudio/secure-cookie-key, which is
           projected from the chart-managed secret even when the key is autogenerated. */ -}}
    {{- if or .Values.launcherPem.existingSecret .Values.launcherPem.value .Values.secureCookieKey.existingSecret .Values.secureCookieKey.value .Values.global.secureCookieKey.existingSecret .Values.global.secureCookieKey.value .Values.config.database.conf.existingSecret .Values.config.secret .Values.config.existingSecrets (not .Values.pod.runAsRoot) }}
    - name: rstudio-secret
      mountPath: "/mnt/secret-configmap/rstudio/"
    {{- end }}
    {{- if and (include "rstudio-workbench.sssd.active" .) (or $sssd.conf .Values.config.userProvisioning) }}
    {{- /* Not mounted straight to /etc/sssd/conf.d: the mount would arrive owned by a non-root
           group, which SSSD rejects. The sssd program copies it there as root:root 0600. */}}
    - name: rstudio-user
      mountPath: "/mnt/user-provisioning/"
    {{- end }}
    - name: etc-rstudio
      mountPath: "/etc/rstudio"
    - name: mnt-dynamic
      mountPath: "/mnt/dynamic"
    {{- if or (gt (int .Values.replicas) 1) .Values.loadBalancer.forceEnabled }}
    - name: mnt-load-balancer
      mountPath: "/mnt/load-balancer"
    {{- end }}
    - name: rstudio-rsw-startup
      mountPath: "/startup/base"
    {{- if .Values.launcher.enabled }}
    - name: rstudio-launcher-startup
      mountPath: "/startup/launcher"
    {{- end }}
    {{- if or (include "rstudio-workbench.sssd.active" .) .Values.config.startupUserProvisioning }}
    - name: rstudio-user-startup
      mountPath: "/startup/user-provisioning"
    {{- end }}
    {{- if .Values.config.startupCustom }}
    - name: rstudio-custom-startup
      mountPath: "/startup/custom"
    {{- end }}
    {{- if .Values.config.pam }}
      {{- /* sortAlpha: sprig keys returns Go map order, which varies between renders */}}
      {{- range $i, $pamFileName := keys .Values.config.pam | sortAlpha }}
    - name: rstudio-pam
      mountPath: "/etc/pam.d/{{ $pamFileName }}"
      subPath: "{{ $pamFileName }}"
      {{- end }}
    {{- end }}
    {{- include "rstudio-library.license-mount" (dict "license" ( .Values.license )) | nindent 4 }}
    {{- /* TODO: path collision problems... would be ideal to not have to maintain both long term */}}
    {{- if .Values.jobJsonOverridesFiles }}
    - name: rstudio-job-overrides-old
      mountPath: "/mnt/job-json-overrides"
    {{- end }}
    {{- if $useNewerOverrides }}
    - name: rstudio-job-overrides-new
      mountPath: "/mnt/job-json-overrides-new"
    {{- end }}
    {{- if .Values.launcher.enabled }}
    {{- /* Back the Kubernetes launcher scratch-path with an emptyDir so it is governed by fsGroup
           and comes up group-writable for the non-root launcher. Without this, the useTemplates
           subPath mounts below force kubelet to pre-create this dir on the container rootfs as
           root-owned, which an unprivileged prestart cannot chmod. */}}
    - name: launcher-kubernetes-scratch
      mountPath: "/var/lib/rstudio-launcher/Kubernetes"
    {{- end }}
    {{- if .Values.launcher.useTemplates }}
    # mount into the default scratch-path... what if it gets changed?
    - name: session-templates
      mountPath: "/var/lib/rstudio-launcher/Kubernetes/rstudio-library-templates-data.tpl"
      subPath: "rstudio-library-templates-data.tpl"
    - name: session-templates
      mountPath: "/var/lib/rstudio-launcher/Kubernetes/job.tpl"
      subPath: "job.tpl"
    - name: session-templates
      mountPath: "/var/lib/rstudio-launcher/Kubernetes/service.tpl"
      subPath: "service.tpl"
    {{- end }}
    {{- if (include "rstudio-workbench.positronInitEnabled" .) }}
    - name: positron-components
      mountPath: {{ include "rstudio-workbench.positronMountPath" . | quote }}
    {{- end }}
    {{- if .Values.pod.volumeMounts }}
    {{- toYaml .Values.pod.volumeMounts | nindent 4 }}
    {{- end }}
  resources:
    {{- if .Values.resources.requests.enabled }}
    requests:
      memory: "{{ .Values.resources.requests.memory }}"
      cpu: "{{ .Values.resources.requests.cpu }}"
      ephemeral-storage: "{{ .Values.resources.requests.ephemeralStorage }}"
    {{- end }}
    {{- if .Values.resources.limits.enabled }}
    limits:
      memory: "{{ .Values.resources.limits.memory }}"
      cpu: "{{ .Values.resources.limits.cpu }}"
      ephemeral-storage: "{{ .Values.resources.limits.ephemeralStorage }}"
    {{- end }}
  {{- if .Values.livenessProbe.enabled }}
    {{- $liveness := omit .Values.livenessProbe "enabled" }}
    {{- with $liveness }}
  livenessProbe:
      {{- toYaml . | nindent 10 }}
    {{- end }}
  {{- end }}
  {{- if .Values.startupProbe.enabled }}
    {{- $startup := omit .Values.startupProbe "enabled" }}
    {{- with $startup}}
  startupProbe:
      {{- toYaml . | nindent 10 }}
    {{- end }}
  {{- end }}
  {{- if .Values.readinessProbe.enabled }}
    {{- $readiness := omit .Values.readinessProbe "enabled" }}
    {{- with $readiness }}
  readinessProbe:
      {{- toYaml . | nindent 10 }}
    {{- end }}
  {{- end }}
{{- if and .Values.prometheus.legacy .Values.prometheusExporter.enabled }}
- name: exporter
  image: "{{ .Values.prometheusExporter.image.repository }}:{{ .Values.prometheusExporter.image.tag }}"
  imagePullPolicy: "{{ .Values.prometheusExporter.image.imagePullPolicy }}"
  args:
    - "--graphite.mapping-config=/mnt/graphite/graphite-mapping.yaml"
  volumeMounts:
    - name: graphite-exporter-config
      mountPath: "/mnt/graphite/"
  ports:
  - containerPort: 9108
    name: metrics
  {{- with .Values.prometheusExporter.resources }}
  resources:
    {{ toYaml . | nindent 10 }}
  {{- end }}
  securityContext:
    {{- toYaml .Values.prometheusExporter.securityContext | nindent 4 }}
{{- end }}
{{- if .Values.pod.sidecar }}
{{ toYaml .Values.pod.sidecar }}
{{- end }}
volumes:
{{- if or .Values.sharedStorage.create .Values.sharedStorage.mount }}
- name: rstudio-shared-storage
  persistentVolumeClaim:
    claimName: {{default (print (include "rstudio-workbench.fullname" .) "-shared-storage" ) .Values.sharedStorage.name }}
{{- end }}
{{- if or .Values.homeStorage.create .Values.homeStorage.mount }}
- name: rstudio-home-storage
  persistentVolumeClaim:
    claimName: {{default (print (include "rstudio-workbench.fullname" .) "-home-storage" ) .Values.homeStorage.name }}
{{- end }}
{{- if .Values.jobJsonOverridesFiles }}
- name: rstudio-job-overrides-old
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-overrides-old
    defaultMode: {{ .Values.config.defaultMode.jobJsonOverrides }}
{{- end }}
{{- if $useNewerOverrides }}
- name: rstudio-job-overrides-new
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-overrides-new
    defaultMode: {{ .Values.config.defaultMode.jobJsonOverrides }}
{{- end }}
- name: etc-rstudio
  emptyDir: {}
- name: mnt-dynamic
  emptyDir: {}
{{- if or (gt (int .Values.replicas) 1) .Values.loadBalancer.forceEnabled }}
{{- /* prestart-workbench.bash writes the load-balancer config here when RSW_LOAD_BALANCING
       is set. Without a mounted volume the path is on the read-only-by-default root fs,
       which a non-root pod (pod.runAsRoot: false) cannot write to. fsGroup makes the
       emptyDir group-writable for the unprivileged user. */}}
- name: mnt-load-balancer
  emptyDir: {}
{{- end }}
- name: rstudio-config
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-config
    defaultMode: {{ .Values.config.defaultMode.server }}
- name: rstudio-session-config
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-session
    defaultMode: {{ .Values.config.defaultMode.session }}
{{- if .Values.config.sessionSecret }}
- name: rstudio-session-secret
  secret:
    secretName: {{ include "rstudio-workbench.fullname" . }}-session-secret
    defaultMode: {{ .Values.config.defaultMode.sessionSecret }}
{{- end }}
- name: rstudio-prestart
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-prestart
    defaultMode: {{ .Values.config.defaultMode.prestart }}
- name: rstudio-rsw-startup
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-start-rsw
    defaultMode: {{ .Values.config.defaultMode.startup }}
{{- if .Values.launcher.enabled }}
- name: rstudio-launcher-startup
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-start-launcher
    defaultMode: {{ .Values.config.defaultMode.startup }}
- name: launcher-kubernetes-scratch
  emptyDir: {}
{{- end }}
{{- if or (include "rstudio-workbench.sssd.active" .) .Values.config.startupUserProvisioning }}
- name: rstudio-user-startup
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-start-user
    defaultMode: {{ .Values.config.defaultMode.startup }}
{{- end }}
{{- if .Values.config.startupCustom }}
- name: rstudio-custom-startup
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-start-custom
    defaultMode: {{ .Values.config.defaultMode.startup }}
{{- end }}
{{- if .Values.config.pam }}
- name: rstudio-pam
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-pam
    defaultMode: {{ .Values.config.defaultMode.pam }}
{{- end }}
{{- /* Create rstudio-secret volume when any secret content needs to be projected into the pod.
       This includes both existingSecret references AND direct .value settings for launcherPem and secureCookieKey. */ -}}
{{- if or .Values.launcherPem.existingSecret .Values.launcherPem.value .Values.secureCookieKey.existingSecret .Values.secureCookieKey.value .Values.global.secureCookieKey.existingSecret .Values.global.secureCookieKey.value .Values.config.database.conf.existingSecret .Values.config.secret .Values.config.existingSecrets (not .Values.pod.runAsRoot) }}
- name: rstudio-secret
  projected:
    sources:
{{- if .Values.config.secret }}
{{- range $key, $value := .Values.config.secret }}
    - secret:
        name: {{ include "rstudio-workbench.fullname" $ }}-secret
        items:
        - key: {{ $key }}
          path: {{ $key }}
          mode: {{ $secretMode }}
{{- end }}
{{- end }}
{{- if .Values.launcherPem.existingSecret  }}
    - secret:
        name: {{ .Values.launcherPem.existingSecret }}
        items:
        - key: launcher.pem
          path: launcher.pem
          mode: {{ $secretMode }}
{{- end }}
{{- /* Project launcher.pem from chart-managed secret when using .value (not existingSecret). */ -}}
{{- if and .Values.launcherPem.value (not .Values.launcherPem.existingSecret) }}
    - secret:
        name: {{ include "rstudio-workbench.fullname" . }}-secret
        items:
        - key: launcher.pem
          path: launcher.pem
          mode: {{ $secretMode }}
{{- end }}
{{- if and .Values.secureCookieKey.existingSecret (not .Values.global.secureCookieKey.existingSecret) }}
    - secret:
        name: {{ .Values.secureCookieKey.existingSecret }}
        items:
        - key: secure-cookie-key
          path: secure-cookie-key
          mode: {{ $secretMode }}
{{- end }}
{{- if .Values.global.secureCookieKey.existingSecret }}
    - secret:
        name: {{ .Values.global.secureCookieKey.existingSecret }}
        items:
        - key: secure-cookie-key
          path: secure-cookie-key
          mode: {{ $secretMode }}
{{- end }}
{{- /* Project secure-cookie-key from the chart-managed secret when not using an existingSecret.
       Fires for an explicit .value, and also for the autogenerated key in rootless mode, where the
       launcher.conf default reads the shared key from /mnt/secret-configmap/rstudio/secure-cookie-key
       (so the launcher does not self-generate a key that fails to verify rserver-signed requests). */ -}}
{{- if and (or .Values.secureCookieKey.value .Values.global.secureCookieKey.value (not .Values.pod.runAsRoot)) (not (or .Values.secureCookieKey.existingSecret .Values.global.secureCookieKey.existingSecret)) }}
    - secret:
        name: {{ include "rstudio-workbench.fullname" . }}-secret
        items:
        - key: secure-cookie-key
          path: secure-cookie-key
          mode: {{ $secretMode }}
{{- end }}
{{- if .Values.config.database.conf.existingSecret  }}
    - secret:
        name: {{ .Values.config.database.conf.existingSecret }}
        items:
        - key: database.conf
          path: database.conf
          mode: {{ $secretMode }}
{{- end }}
{{- range .Values.config.existingSecrets }}
    - secret:
        name: {{ .name }}
        items:
        {{- range .items }}
        - key: {{ .key }}
          path: {{ .path }}
          mode: {{ $secretMode }}
        {{- end }}
{{- end }}
{{- end }}
{{- if and (include "rstudio-workbench.sssd.active" .) (or $sssd.conf .Values.config.userProvisioning) }}
- name: rstudio-user
  secret:
    secretName: {{ include "rstudio-workbench.fullname" . }}-user
    defaultMode: {{ .Values.config.defaultMode.userProvisioning }}
{{- end }}
{{ include "rstudio-library.license-volume" (dict "license" ( .Values.license ) "fullName" (include "rstudio-workbench.fullname" .)) }}
{{- if and .Values.prometheus.legacy .Values.prometheusExporter.enabled }}
- name: graphite-exporter-config
  configMap:
    name: {{ include "rstudio-workbench.fullname" . }}-graphite
    defaultMode: {{ .Values.config.defaultMode.server }}
{{- end }}
{{- if .Values.launcher.useTemplates }}
- name: session-templates
  configMap:
    name: {{ include "rstudio-workbench.fullname" .}}-templates
    defaultMode: {{ .Values.config.defaultMode.server }}
{{- end }}
{{- if (include "rstudio-workbench.positronInitEnabled" .) }}
- name: positron-components
  emptyDir: {}
{{- end }}
{{- if .Values.pod.volumes }}
{{ toYaml .Values.pod.volumes }}
{{- end }}
{{- end }}

{{/*
Gate for attaching the Positron init container to the Workbench pod.
Renders "true" when enabled, "" otherwise, so callers can use it in
`if (include ...)` and compose it with `or` in larger conditions.
*/}}
{{- define "rstudio-workbench.positronInitEnabled" -}}
{{- if and .Values.components.enabled .Values.components.positron.version -}}
true
{{- end -}}
{{- end -}}

{{/*
Versioned mount path for Positron on the Workbench pod. The positron-init
container flattens artifacts into /mnt/init; this emptyDir is mounted at
the version path so positron.conf `exe` resolves correctly.
Returns empty when the gate is off, so callers compose safely.
*/}}
{{- define "rstudio-workbench.positronMountPath" -}}
{{- if (include "rstudio-workbench.positronInitEnabled" .) -}}
{{- printf "/usr/lib/rstudio-server/bin/positron-server/%s" .Values.components.positron.version -}}
{{- end -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "rstudio-workbench.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "rstudio-workbench.labels" -}}
helm.sh/chart: {{ include "rstudio-workbench.chart" . }}
{{ include "rstudio-workbench.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "rstudio-workbench.selectorLabels" -}}
app.kubernetes.io/name: {{ include "rstudio-workbench.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
    Defines the default launcherMounts (if not defined)
        Precedence:
            - If homeStorage.create or homeStorage.mount, then:
                - If config.serverDcf.launcher-mounts is a string, use that
                - If a list or dict, check if the MountPath or ClaimName is already in use
                  - If so, use existing mounts
                  - If not, add homeStorage mount
                - Otherwise use existing mounts
            - Otherwise use .Values.config.serverDcf.launcher-mounts
*/}}
{{- define "rstudio-workbench.config.launcherMounts" -}}
{{- $currentMounts := index $.Values.config.serverDcf "launcher-mounts"  }}
{{- $claimNameDefault := printf "%s-home-storage" (include "rstudio-workbench.fullname" . ) }}
{{- $claimName := default $claimNameDefault $.Values.homeStorage.name }}
{{- $finalMount := list }}
{{- /* only alter things if homeStorage is defined and enabled */ -}}
{{- if and (or $.Values.homeStorage.create $.Values.homeStorage.mount) $.Values.session.defaultHomeMount -}}
    {{- /* preserve strings */ -}}
    {{- if kindIs "string" $currentMounts }}
        {{- $finalMount = $currentMounts }}
    {{- /* for lists and dicts, potentially append */ -}}
    {{- else if or (kindIs "map" $currentMounts) (kindIs "slice" $currentMounts) }}
        {{- $tmpMounts := list }}
        {{- /* ensure $tmpMounts is a list */ -}}
        {{- if kindIs "map" $currentMounts }}
            {{- $tmpMounts = append $tmpMounts $currentMounts }}
        {{- else }}
            {{- $tmpMounts = $currentMounts }}
        {{- end }}

        {{- /* check if the defaultMount (of the homeStorage PVC) is already defined by the user */ -}}
        {{- /* TODO: implement a helper that does this lookup for us... so we can reuse in NOTES */ -}}
        {{- $mountAlreadyDefined := false }}
        {{- range $i, $elt := $tmpMounts }}
            {{- if hasKey $elt "MountPath" }}
              {{- if regexMatch (printf "^%s" (index $elt "MountPath" )) $.Values.homeStorage.path }}
                {{- /* the existing volume is a prefix of the homeStorage path */ -}}
                {{- $mountAlreadyDefined = true }}
              {{- end }}
              {{- if regexMatch (printf "^%s" $.Values.homeStorage.path) (index $elt "MountPath") }}
                {{- /* the existing volume is prefixed by the homeStorage path */ -}}
                {{- $mountAlreadyDefined = true }}
              {{- end }}
            {{- end }}
            {{- if hasKey $elt "ClaimName" }}
              {{- if eq (index $elt "ClaimName") $claimName }}
                {{- /* the existing volume already targets this same claim */ -}}
                {{- $mountAlreadyDefined = true }}
              {{- end }}
            {{- end }}
        {{- end }}

        {{- /* only alter $tmpMounts if claim is not provided by the user */ -}}
        {{- if not $mountAlreadyDefined }}
            {{- $defaultMount := (dict "MountType" "KubernetesPersistentVolumeClaim" "MountPath" $.Values.homeStorage.path "ClaimName" $claimName ) }}
            {{- if .Values.homeStorage.subPath }}
              {{- $defaultMount = merge $defaultMount (dict "SubPath" .Values.homeStorage.subPath )}}
            {{- end }}
            {{- $tmpMounts = append $tmpMounts $defaultMount}}
        {{- end }}

        {{- $finalMount = $tmpMounts }}
    {{- /* otherwise, do nothing */ -}}
    {{- else }}
        {{- /* we do not know how to handle any other types */ -}}
        {{- $finalMount = $currentMounts }}
    {{- end }}
{{- else }}
    {{- $finalMount = $currentMounts }}
{{- end }}
{{- include "rstudio-library.config.dcf" (dict "launcher-mounts" $finalMount ) }}
{{- end }}

{{/*
    Precedence:
      - .Values.launcherPem.existingSecret
      - .Values.launcherPem.value
      - auto-generated value
          - we check to see if the secret is already created
          - if it is, we warn and leave it alone
*/}}
{{- define "rstudio-workbench.launcherPem" -}}
{{- $pemVar := "" }}
{{- if $.Values.launcherPem.existingSecret -}}
{{- $currentSecret := lookup "v1" "Secret" $.Release.Namespace $.Values.launcherPem.existingSecret -}}
{{- if $currentSecret }}
{{- $pemVar = get $currentSecret.data "launcher.pem" | b64dec }}
{{- else -}}
{{- fail (print "Launcher PEM existing secret " $.Values.launcherPem.existingSecret " not found in namespace " $.Release.Namespace) -}}
{{- end -}}
{{- else if ne $.Values.launcherPem.value "" -}}
{{- $pemVar = $.Values.launcherPem.value -}}
{{- else if and (eq $.Values.launcherPem.value "") (eq $.Values.launcherPem.existingSecret "") -}}
{{- $secretName := print (include "rstudio-workbench.fullname" .) "-secret" }}
{{- $currentSecret := lookup "v1" "Secret" $.Release.Namespace $secretName }}
{{- if and $currentSecret (not .Values.dangerRegenerateAutomatedValues) }}
{{- $pemVar = get $currentSecret.data "launcher.pem" | b64dec }}
{{- else }}
{{- $pemVar = genPrivateKey "rsa" -}}
{{- end }}
{{- end -}}
{{ print $pemVar }}
{{ end }}

{{/*
    Precedence:
      - .Values.global.secureCookieKey.existingSecret
      - .Values.global.secureCookieKey.value
      - .Values.secureCookieKey.existingSecret
      - .Values.secureCookieKey.value
      - auto-generated value
          - we check to see if the secret is already created
          - if it is, we warn and leave it alone
*/}}
{{- define "rstudio-workbench.secureCookieKey" -}}
{{- $cookieVar := "" }}
{{- if ne $.Values.global.secureCookieKey.existingSecret "" -}}
{{- $currentSecret := lookup "v1" "Secret" $.Release.Namespace $.Values.global.secureCookieKey.existingSecret -}}
{{- if $currentSecret }}
{{- $cookieVar = get $currentSecret.data "secure-cookie-key" | b64dec }}
{{- else -}}
{{- fail (print "Global secureCookieKey existing secret " $.Values.global.secureCookieKey.existingSecret " not found in namespace " $.Release.Namespace) -}}
{{- end -}}
{{- else if ne $.Values.global.secureCookieKey.value "" -}}
{{- $cookieVar = $.Values.global.secureCookieKey.value -}}
{{- else if ne $.Values.secureCookieKey.existingSecret "" -}}
{{- $currentSecret := lookup "v1" "Secret" $.Release.Namespace $.Values.secureCookieKey.existingSecret -}}
{{- if $currentSecret }}
{{- $cookieVar = get $currentSecret.data "secure-cookie-key" | b64dec }}
{{- else -}}
{{- fail (print "SecureCookieKey existing secret " $.Values.secureCookieKey.existingSecret " not found in namespace " $.Release.Namespace) -}}
{{- end -}}
{{- else if ne $.Values.secureCookieKey.value "" -}}
{{- $cookieVar = $.Values.secureCookieKey.value -}}
{{- else if eq ($cookieVar) ("") -}}
{{- $secretName := print (include "rstudio-workbench.fullname" .) "-secret" }}
{{- $currentSecret := lookup "v1" "Secret" $.Release.Namespace $secretName }}
{{- if and $currentSecret (not .Values.dangerRegenerateAutomatedValues ) }}
{{- $cookieVar = get $currentSecret.data "secure-cookie-key" | b64dec }}
{{- else }}
{{- $cookieVar = uuidv4 -}}
{{- end }}
{{- end -}}
{{ print $cookieVar }}
{{ end }}

{{- define "rstudio-workbench.launcherNamespace" -}}
{{- $myvar := $.Release.Namespace -}}
{{- if $.Values.launcherNamespace -}}
{{- $myvar = $.Values.launcherNamespace -}}
{{- end -}}
{{ print $myvar }}
{{ end }}

{{- define "rstudio-workbench.pod.annotations" -}}
{{- range $key,$value := $.Values.pod.annotations -}}
{{ $key }}: {{ $value | quote }}
{{ end }}
{{- end -}}


{{- define "rstudio-workbench.xdg-config-dirs" -}}
{{  trimSuffix ":" ( join ":" (list .Values.xdgConfigDirs (join ":" .Values.xdgConfigDirsExtra) ) ) }}
{{- end -}}

{{- /*
  The config.server, config.session and config.profiles sections render every file as .ini, the
  same way whatever its name. Two tables describe the files that need more than that. They drive
  only the checks in rstudio-workbench.config.validate and the NOTES warnings, never rendering.

  Each row has:
    pattern: a regular expression matched against the file name
    scopes: (table 1 only) the keys under .Values.config the row applies to
*/ -}}

{{- /*
  Table 1: rules for where a file can go and how it can be written. The first matching row wins.
    allow: true, if the file is fine as written
    message: otherwise, the error, after "config.<scope>.<file>: "
    stringOk: true, if a string is fine (the file just isn't .ini, so a map or a list won't work)
  An empty value, such as the notifications.conf: {} default, is always fine.
*/ -}}
{{- define "rstudio-workbench.config.fileRules" -}}
- scopes: [profiles]
  pattern: '^launcher\..+\.profiles\.conf$'
  allow: true
- scopes: [profiles]
  pattern: '.*'  # any other file in config.profiles
  message: >-
    config.profiles only takes launcher.*.profiles.conf files. Move it to config.server.
- scopes: [server]
  pattern: '^notifications\.conf$'
  message: >-
    Sessions read notifications.conf, so move it to config.session, as a string
    (notifications.conf: |).
- scopes: [session]
  pattern: '^notifications\.conf$'
  stringOk: true
  message: >-
    notifications.conf is a DCF file, not an .ini file. Write the whole file as a string
    (notifications.conf: |).
- scopes: [server, session]
  pattern: '^r-versions$'
  stringOk: true
  message: >-
    r-versions is a DCF file, not an .ini file. Write the whole file as a string
    (r-versions: |) in config.session, where both the server and sessions read it.
- scopes: [server, session]
  pattern: '\.json$'
  stringOk: true
  message: >-
    This is a JSON file, not an .ini file. Write the whole file as a string.
{{- end }}

{{- /*
  Table 2: .ini files that depend on the order of their sections or entries, wherever they are
  placed (where a file may go is table 1's job). Only these accept a list
  (rstudio-library.config.ini's list form, which keeps the order written), and writing one as a
  map gets a NOTES warning.
    label: the file name as shown to users
*/ -}}
{{- define "rstudio-workbench.config.orderedFiles" -}}
- pattern: '^profiles$'
  label: profiles
- pattern: '^launcher\..+\.profiles\.conf$'
  label: launcher.*.profiles.conf
- pattern: '^launcher\..+\.resources\.conf$'
  label: launcher.*.resources.conf
- pattern: '^repos\.conf$'
  label: repos.conf
{{- end }}

{{- /*
  Finds the row of a config file table that matches a file

  Takes a dict:
    table: the name of the table template
    scope: the key under .Values.config
    file: the file name
  Returns the first matching row as YAML (use fromYaml), or an empty string. A row without scopes
  matches in every section.
*/ -}}
{{- define "rstudio-workbench.config.match" -}}
{{- $scope := .scope }}
{{- $file := .file }}
{{- $match := "" }}
{{- range $row := (include .table . | fromYamlArray) }}
  {{- if and (not $match) (or (not $row.scopes) (has $scope $row.scopes)) (regexMatch $row.pattern $file) }}
    {{- $match = toYaml $row }}
  {{- end }}
{{- end }}
{{- $match }}
{{- end }}

{{- /*
  Checks the files in config.server, config.session, config.profiles and config.serverDcf, in
  order, failing on the first problem:
    1. Each file follows its rule in table 1.
    2. A file name is in only one of config.server, config.serverDcf and config.profiles: all three
       are written to the same ConfigMap, where the last copy silently wins.
    3. Only order-sensitive .ini files (table 2) are written as a list.
    4. The entries Workbench requires are present. Two chart defaults in values.yaml are lists
       (config.session.repos.conf and the cluster of config.server.launcher.conf), and Helm
       replaces a list default as a whole instead of merging into it, so a value that leaves out a
       required entry no longer gets it from the default:
         - repos.conf needs a CRAN entry: Workbench ignores the file without one.
         - every [cluster] in launcher.conf needs a name and a type.
       A string is used as-is, and null omits the file or the section.
*/ -}}
{{- define "rstudio-workbench.config.validate" -}}
{{- $config := .Values.config }}
{{- range $scope := list "server" "session" "profiles" }}
  {{- range $file, $content := (get $config $scope | default dict) }}
    {{- $rule := include "rstudio-workbench.config.match" (dict "table" "rstudio-workbench.config.fileRules" "scope" $scope "file" $file) | fromYaml }}
    {{- if and $rule.message (not $rule.allow) $content (not (and $rule.stringOk (kindIs "string" $content))) }}
      {{- fail (printf "\n\nconfig.%s.%s: %s" $scope $file $rule.message) }}
    {{- end }}
  {{- end }}
{{- end }}
{{- $seen := dict }}
{{- range $scope := list "server" "serverDcf" "profiles" }}
  {{- range $file, $content := (get $config $scope | default dict) }}
    {{- if not (kindIs "invalid" $content) }}
      {{- if hasKey $seen $file }}
        {{- fail (printf "\n\nconfig.%s.%s and config.%s.%s are both written to /mnt/configmap/rstudio/%s, so only one would be used (one of them may be a chart default). Set it in one place only." (get $seen $file) $file $scope $file $file) }}
      {{- end }}
      {{- $_ := set $seen $file $scope }}
    {{- end }}
  {{- end }}
{{- end }}
{{- $accepted := list }}
{{- range $row := (include "rstudio-workbench.config.orderedFiles" . | fromYamlArray) }}
  {{- $accepted = append $accepted $row.label }}
{{- end }}
{{- range $scope := list "server" "session" "profiles" }}
  {{- range $file, $content := (get $config $scope | default dict) }}
    {{- if and (kindIs "slice" $content) (not (include "rstudio-workbench.config.match" (dict "table" "rstudio-workbench.config.orderedFiles" "scope" $scope "file" $file))) }}
      {{- fail (printf "\n\nconfig.%s.%s is written as a list, but only order-sensitive files accept a list (%s). Write it as a map; to repeat a section, give that section a list of maps." $scope $file (join ", " $accepted)) }}
    {{- end }}
  {{- end }}
{{- end }}
{{- $session := default dict $config.session }}
{{- $repos := get $session "repos.conf" }}
{{- if and (hasKey $session "repos.conf") (or (kindIs "map" $repos) (kindIs "slice" $repos)) }}
  {{- $hasCran := false }}
  {{- range $entry := (kindIs "map" $repos | ternary (list $repos) $repos) }}
    {{- if and (kindIs "map" $entry) (hasKey $entry "CRAN") }}
      {{- $hasCran = true }}
    {{- end }}
  {{- end }}
  {{- if not $hasCran }}
    {{- fail "\n\nconfig.session.repos.conf has no CRAN entry, and Workbench ignores a repos.conf without one. Setting repos.conf replaces the chart's default instead of adding to it, so include CRAN yourself (the default is `- CRAN: https://packagemanager.posit.co/cran/__linux__/noble/latest`). Set repos.conf to null to omit the file." }}
  {{- end }}
{{- end }}
{{- $launcherConf := get (default dict $config.server) "launcher.conf" }}
{{- if and (kindIs "map" $launcherConf) (hasKey $launcherConf "cluster") }}
  {{- $clusters := get $launcherConf "cluster" }}
  {{- range $cluster := (kindIs "slice" $clusters | ternary $clusters (list $clusters)) }}
    {{- if not (and (kindIs "map" $cluster) (get $cluster "name") (get $cluster "type")) }}
      {{- fail "\n\nconfig.server.launcher.conf: every cluster needs a name and a type. Setting cluster replaces the chart's default instead of adding to it, so include both yourself (the default is `- {name: Kubernetes, type: Kubernetes}`). Set cluster to null to omit the section." }}
    {{- end }}
  {{- end }}
{{- end }}
{{- end }}
