{{- /*
Scaling and disruption: an HPA holding CPU utilization when a range's max is above its min, given
(dict "root" $ "apiVersion" group-version "kind" controller), a canary's Rollout or a Deployment or StatefulSet, and on
the same controller, where the values ask for rightsizing, a VerticalPodAutoscaler in Off mode, whose recommendations
only report what the requests should be; a worker's KEDA ScaledObject, its triggers rendered as resolved, reading any
credential from the container's SERVICE_KEY variables; and a PodDisruptionBudget letting one pod go at a time when at
least two run.
*/ -}}

{{- define "lib-app.hpa" }}
{{- $scaling := .root.Values.scaling }}
{{- if and (ne (dig "engine" "hpa" $scaling) "keda") (gt (int $scaling.max) (int $scaling.min)) }}
---
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  {{- include "lib-app.metadata" (list .root .root.Values.name) | nindent 2 }}
spec:
  scaleTargetRef:
    apiVersion: {{ .apiVersion }}
    kind: {{ .kind }}
    name: {{ .root.Values.name | quote }}
  minReplicas: {{ int $scaling.min }}
  maxReplicas: {{ int $scaling.max }}
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: {{ int $scaling.cpu }}
{{- end }}
{{- if .root.Values.rightsizing }}
---
apiVersion: autoscaling.k8s.io/v1
kind: VerticalPodAutoscaler
metadata:
  {{- include "lib-app.metadata" (list .root .root.Values.name) | nindent 2 }}
spec:
  targetRef:
    apiVersion: {{ .apiVersion }}
    kind: {{ .kind }}
    name: {{ .root.Values.name | quote }}
  updatePolicy:
    updateMode: "Off"
{{- end }}
{{- end -}}

{{- define "lib-app.pdb" }}
{{- if gt (int .Values.scaling.min) 1 }}
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  {{- include "lib-app.metadata" (list . .Values.name) | nindent 2 }}
spec:
  maxUnavailable: 1
  selector:
    matchLabels:
      {{- include "lib-app.selector" . | nindent 6 }}
{{- end }}
{{- end -}}

{{- define "lib-app.scaledobject" }}
{{- $scaling := .Values.scaling }}
{{- if eq (dig "engine" "hpa" $scaling) "keda" }}
{{- if lt (int $scaling.max) (int $scaling.min) }}
{{- fail (printf "lib-app: scaling.max %d is below scaling.min %d" (int $scaling.max) (int $scaling.min)) }}
{{- end }}
---
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  {{- include "lib-app.metadata" (list . .Values.name) | nindent 2 }}
spec:
  scaleTargetRef:
    name: {{ .Values.name | quote }}
  minReplicaCount: {{ int $scaling.min }}
  maxReplicaCount: {{ int $scaling.max }}
  triggers:
    {{- range $scaling.triggers }}
    - type: {{ .type | quote }}
      metadata:
        {{- range $parameter, $value := .metadata }}
        {{ $parameter }}: {{ $value | quote }}
        {{- end }}
    {{- end }}
{{- end }}
{{- end -}}
