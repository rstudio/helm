{{- /*
  Gateway API group/version for HTTPRoute and related resources
*/ -}}
{{- define "rstudio-library.gateway.apiVersion" -}}
gateway.networking.k8s.io/v1
{{- end -}}

{{- /*
  Map Ingress pathType values to Gateway API HTTPPathMatch type values.
  Takes the pathType string. An empty value means Prefix.
  Accepted: Prefix, PathPrefix, Exact, RegularExpression.
  Gateway API has no ImplementationSpecific path type, so that value fails the render,
  and so does any unknown value. A typo must not silently match different paths.
*/ -}}
{{- define "rstudio-library.gateway.ingressPathTypeToGateway" -}}
{{- $t := . | default "Prefix" | toString -}}
{{- if or (eq $t "Prefix") (eq $t "PathPrefix") -}}
PathPrefix
{{- else if eq $t "Exact" -}}
Exact
{{- else if eq $t "RegularExpression" -}}
RegularExpression
{{- else if eq $t "ImplementationSpecific" -}}
{{- fail "gatewayApi path type \"ImplementationSpecific\" is not supported: Gateway API has no equivalent. Use Prefix, Exact, or RegularExpression." -}}
{{- else -}}
{{- fail (printf "unknown gatewayApi path type %q: use Prefix, PathPrefix, Exact, or RegularExpression" $t) -}}
{{- end -}}
{{- end -}}

{{- /*
  YAML body for HTTPPathMatch (path.type and path.value), indented under "path:".
  Takes a dict:
    "pathData" — same as ingress path entry: string or map with .path and optional .pathType
*/ -}}
{{- define "rstudio-library.gateway.httpPathMatchBody" -}}
{{- $pathData := .pathData -}}
{{- $path := "/" -}}
{{- $pathType := "Prefix" -}}
{{- if kindIs "string" $pathData -}}
{{- $path = $pathData -}}
{{- else -}}
{{- $path = $pathData.path -}}
{{- if hasKey $pathData "pathType" -}}
{{- $pathType = $pathData.pathType | default "Prefix" -}}
{{- end -}}
{{- end -}}
type: {{ include "rstudio-library.gateway.ingressPathTypeToGateway" $pathType }}
value: {{ $path | quote }}
{{- end -}}

{{- /*
  Kubernetes-safe HTTPRoute name from release fullname and host index (DNS-1123, max 63 chars).
  Takes a dict: "fullName" and "index" (int).
  A name that fits is "<fullName>-gw-<index>". A longer name is shortened and gets
  an 8-character hash of the whole fullName, so two long names that share a prefix stay unique.
*/ -}}
{{- define "rstudio-library.gateway.httpRouteName" -}}
{{- $fullName := .fullName | toString -}}
{{- $idx := int .index -}}
{{- $plain := printf "%s-gw-%d" $fullName $idx -}}
{{- if le (len $plain) 63 -}}
{{- $plain -}}
{{- else -}}
{{- $suffix := printf "-%s-gw-%d" (sha256sum $fullName | trunc 8) $idx -}}
{{- printf "%s%s" ($fullName | trunc (int (sub 63 (len $suffix))) | trimSuffix "-") $suffix -}}
{{- end -}}
{{- end -}}

{{- /*
  Service backendRef for HTTPRoute. The port must be numeric for standard Service refs,
  so a named port fails the render instead of becoming port 0.
  Takes a dict: "svcName", "svcPort"
*/ -}}
{{- define "rstudio-library.gateway.serviceBackendRef" -}}
{{- $svcName := .svcName -}}
{{- $svcPort := .svcPort -}}
{{- if not (regexMatch "^[0-9]+$" (toString $svcPort)) -}}
{{- fail (printf "gatewayApi backendRef service port %q must be a number. Gateway API does not accept named Service ports." (toString $svcPort)) -}}
{{- end -}}
- name: {{ $svcName }}
  port: {{ $svcPort | int }}
{{- end -}}
