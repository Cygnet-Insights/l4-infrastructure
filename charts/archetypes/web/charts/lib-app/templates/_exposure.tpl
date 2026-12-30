{{- /*
How a workload is reached: a Service of the given name on its http port, given (dict "root" $ "name" name "headless"
bool "named" bool), headless for a stateful workload's stable names, named with the workload's named ports beside it,
which a stateful workload's <name>-http, its routes' alone, is not; and one HTTPRoute per domain through Gateway platform in
platform-system, the names every landing zone creates, to the Service given (dict "root" $ "service" name): a web or
static workload's own, a stateful workload's <name>-http on port 80 beside its headless one; the domain's routes send
their path prefixes to other workloads' Services first (_routes.tpl).
*/ -}}

{{- define "lib-app.service" }}
{{- $root := .root }}
---
apiVersion: v1
kind: Service
metadata:
  {{- include "lib-app.metadata" (list $root .name) | nindent 2 }}
spec:
  {{- if .headless }}
  clusterIP: None
  {{- end }}
  selector:
    {{- include "lib-app.selector" $root | nindent 4 }}
  ports:
    - name: http
      port: {{ ternary (int $root.Values.port) 80 .headless }}
      targetPort: http
      protocol: TCP
    {{- if .named }}
    {{- range $root.Values.ports }}
    - name: {{ .name }}
      port: {{ int .port }}
      targetPort: {{ .name }}
      protocol: {{ .protocol }}
    {{- end }}
    {{- end }}
{{- end -}}

{{- define "lib-app.httproutes" -}}
{{- $root := .root }}
{{- $service := .service }}
{{- range $domain := $root.Values.domains }}
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  {{- include "lib-app.metadata" (list $root $domain) | nindent 2 }}
spec:
  parentRefs:
    - group: gateway.networking.k8s.io
      kind: Gateway
      name: platform
      namespace: platform-system
  hostnames:
    - {{ $domain | quote }}
  rules:
    {{- include "lib-app.route-rules" (dict "root" $root "domain" $domain) }}
    - backendRefs:
        - name: {{ $service | quote }}
          port: 80
{{- end }}
{{- end -}}
