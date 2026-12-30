{{- /* The Deployment web, static and worker workloads run. */ -}}

{{- define "lib-app.deployment" }}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  {{- include "lib-app.metadata" (list . .Values.name) | nindent 2 }}
  {{- with include "lib-app.reload" . }}
  {{- . | nindent 2 }}
  {{- end }}
spec:
  {{- with include "lib-app.replicas" . }}
  {{ . }}
  {{- end }}
  selector:
    matchLabels:
      {{- include "lib-app.selector" . | nindent 6 }}
  template:
    metadata:
      labels:
        {{- include "lib-app.labels" . | nindent 8 }}
    spec:
      {{- include "lib-app.pod" . | nindent 6 }}
{{- end -}}
