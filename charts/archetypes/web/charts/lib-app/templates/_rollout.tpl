{{- /*
A canary's Rollout, in place of the web or static workload's Deployment: the same pod template, and the steps the
values give, each a share of the replicas the new revision takes and the wait there, the stable revision keeping its
full count until the new one's pods are ready, none of its pods unavailable. Throughout, the check asks the
readiness path of the new revision's pods alone, through Service <name>-canary, which serves their readiness port on
port 80, sending the workload's first domain as Host where its readiness probe does (hostHeader: domain); a failed check, or the deadline passed without progress, aborts the canary, and the stable revision keeps
serving at its full count. Reloader restarts the Rollout's pods for a changed Secret without a new revision, so a
rotation ships no canary.
*/ -}}

{{- define "lib-app.rollout" }}
{{- $rollout := .Values.rollout }}
{{- $service := printf "%s-canary.%s.svc" .Values.name .Release.Namespace }}
{{- $host := $service }}
{{- if eq (dig "readiness" "httpGet" "hostHeader" "" .Values.probes) "domain" }}
{{- $host = first .Values.domains }}
{{- end }}
---
apiVersion: argoproj.io/v1alpha1
kind: Rollout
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
  progressDeadlineSeconds: {{ int $rollout.deadline }}
  progressDeadlineAbort: true
  strategy:
    canary:
      canaryService: {{ printf "%s-canary" .Values.name | quote }}
      maxUnavailable: 0
      analysis:
        templates:
          - templateName: platform-canary
            clusterScope: true
        args:
          - name: url
            value: {{ printf "http://%s%s" $host $rollout.check.path | quote }}
          - name: service
            value: {{ printf "%s:80" $service | quote }}
      steps:
        {{- range $rollout.steps }}
        - setWeight: {{ int .weight }}
        - pause:
            duration: {{ .pause | quote }}
        {{- end }}
{{- end -}}

{{- define "lib-app.canary-service" }}
{{- $port := .Values.rollout.check.port }}
---
apiVersion: v1
kind: Service
metadata:
  {{- include "lib-app.metadata" (list . (printf "%s-canary" .Values.name)) | nindent 2 }}
spec:
  selector:
    {{- include "lib-app.selector" . | nindent 4 }}
  ports:
    - name: http
      port: 80
      targetPort: {{ ternary (quote $port) (int $port) (kindIs "string" $port) }}
      protocol: TCP
{{- end -}}
