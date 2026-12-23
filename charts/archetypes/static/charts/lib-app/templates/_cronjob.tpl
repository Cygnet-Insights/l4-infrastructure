{{- /*
The CronJob a cron workload runs: on its schedule in UTC, never twice at once, and no pod of a run restarted in place,
so a failed run shows as a failed Job. Suspended, it runs no job until its values say otherwise, as a standby's
schedules wait until the standby serves.
*/ -}}

{{- define "lib-app.cronjob" }}
---
apiVersion: batch/v1
kind: CronJob
metadata:
  {{- include "lib-app.metadata" (list . .Values.name) | nindent 2 }}
spec:
  schedule: {{ .Values.schedule | quote }}
  timeZone: Etc/UTC
  concurrencyPolicy: Forbid
  {{- if .Values.suspended }}
  suspend: true
  {{- end }}
  jobTemplate:
    metadata:
      labels:
        {{- include "lib-app.labels" . | nindent 8 }}
    spec:
      template:
        metadata:
          labels:
            {{- include "lib-app.labels" . | nindent 12 }}
        spec:
          restartPolicy: Never
          {{- include "lib-app.pod" . | nindent 10 }}
{{- end -}}
