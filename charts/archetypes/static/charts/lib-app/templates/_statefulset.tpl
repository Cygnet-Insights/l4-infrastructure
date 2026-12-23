{{- /*
The StatefulSet a stateful workload runs: stable names through its headless Service, and one volume per replica
claimed on its StorageClass, ReadWriteMany for rwx and ReadWriteOnce otherwise, mounted where the values say.
*/ -}}

{{- define "lib-app.statefulset" }}
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  {{- include "lib-app.metadata" (list . .Values.name) | nindent 2 }}
  {{- with include "lib-app.reload" . }}
  {{- . | nindent 2 }}
  {{- end }}
spec:
  serviceName: {{ .Values.name | quote }}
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
  volumeClaimTemplates:
    - metadata:
        name: data
        labels:
          {{- include "lib-app.labels" . | nindent 10 }}
      spec:
        storageClassName: {{ .Values.storage.class | quote }}
        accessModes:
          - {{ ternary "ReadWriteMany" "ReadWriteOnce" (eq .Values.storage.class "rwx") }}
        resources:
          requests:
            storage: {{ .Values.storage.size | quote }}
{{- end -}}
