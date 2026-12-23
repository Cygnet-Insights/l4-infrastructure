{{- /*
What every lib-app object shares: its metadata, the labels that name the workload, client, environment and
archetype, and the pod selector. Every value arrives resolved and validated by the archetype's values.schema.json,
and every scalar is quoted, since a workload may be named on or no.
*/ -}}

{{- define "lib-app.labels" -}}
app.kubernetes.io/name: {{ .Values.name | quote }}
app.kubernetes.io/instance: {{ .Values.name | quote }}
app.kubernetes.io/part-of: {{ .Values.client | quote }}
app.kubernetes.io/component: {{ .Values.archetype | quote }}
platform/client: {{ .Values.client | quote }}
platform/env: {{ .Values.environment | quote }}
{{- include "lib-app.labels-elevated" . }}
{{- end -}}

{{- define "lib-app.selector" -}}
app.kubernetes.io/name: {{ .Values.name | quote }}
app.kubernetes.io/instance: {{ .Values.name | quote }}
{{- end -}}

{{- /* The pods the workload's network policies hold: its own, and with release steps their Jobs' pods too. */ -}}
{{- define "lib-app.policy-selector" -}}
{{- if .Values.release -}}
app.kubernetes.io/name: {{ .Values.name | quote }}
{{- else -}}
{{- include "lib-app.selector" . }}
{{- end -}}
{{- end -}}

{{- /* Metadata for what a before step needs first, given (list $ name): its account, secrets and policies. */ -}}
{{- define "lib-app.metadata-first" -}}
{{- include "lib-app.metadata" . }}
{{- include "lib-app.wave-first" (index . 0) }}
{{- end -}}

{{- /* The sync wave ahead of a before step, as metadata's annotations, or nothing without one. */ -}}
{{- define "lib-app.wave-first" -}}
{{- with .Values.release }}
{{- if .before }}
annotations:
  argocd.argoproj.io/sync-wave: "-2"
{{- end }}
{{- end }}
{{- end -}}

{{- /* Metadata for an object of the workload, given (list $ name). */ -}}
{{- define "lib-app.metadata" -}}
{{- $root := index . 0 -}}
name: {{ index . 1 | quote }}
namespace: {{ $root.Release.Namespace | quote }}
labels:
  {{- include "lib-app.labels" $root | nindent 2 }}
{{- end -}}

{{- /* The replica count, when neither an HPA nor KEDA owns it: a range whose max is its min. */ -}}
{{- define "lib-app.replicas" -}}
{{- $scaling := .Values.scaling -}}
{{- if lt (int $scaling.max) (int $scaling.min) -}}
{{- fail (printf "lib-app: scaling.max %d is below scaling.min %d" (int $scaling.max) (int $scaling.min)) -}}
{{- end -}}
{{- if and (ne (dig "engine" "hpa" $scaling) "keda") (eq (int $scaling.min) (int $scaling.max)) -}}
replicas: {{ int $scaling.min }}
{{- end -}}
{{- end -}}
