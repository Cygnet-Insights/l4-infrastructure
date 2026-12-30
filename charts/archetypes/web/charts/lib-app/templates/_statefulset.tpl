{{- /*
The StatefulSet a stateful workload runs: stable names through its headless Service, and one volume per replica
claimed on its StorageClass, ReadWriteMany for rwx and ReadWriteOnce otherwise, mounted where the values say.
Each claim is rendered here too, one per replica the scaling's ceiling allows, under the name the StatefulSet gives
it, so the StatefulSet adopts it and a bigger size grows it in place: Kubernetes never changes a running StatefulSet's
claim template, which the Application leaves as it was made. The claims are never pruned, so a smaller ceiling or a
removed workload leaves its data for a person to delete.
*/ -}}

{{- define "lib-app.claims" }}
{{- range $ordinal := until (int .Values.scaling.max) }}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  {{- include "lib-app.metadata" (list $ (printf "data-%s-%d" $.Values.name $ordinal)) | nindent 2 }}
  annotations:
    argocd.argoproj.io/sync-options: Prune=false
    helm.sh/resource-policy: keep
spec:
  storageClassName: {{ $.Values.storage.class | quote }}
  accessModes:
    - {{ ternary "ReadWriteMany" "ReadWriteOnce" (eq $.Values.storage.class "rwx") }}
  resources:
    requests:
      storage: {{ $.Values.storage.size | quote }}
{{- end }}
{{- end -}}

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
