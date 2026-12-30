{{- /*
The workload's release steps, each a Job running its own pod once: the image with the step's command or arguments,
the workload's account, env, needs, secrets, writable paths and user, without probes, port, volume or pool: a step
runs on the zone's workers, never on a pool whose GPU nodes take only pods requesting a GPU. Its pod carries
the workload's name and an instance of its own, <name>-before or <name>-after, so no Service sends it traffic while
the workload's policies, selecting the name alone, still hold it. before is an Argo CD Sync hook in wave -1, after
the account, secrets and policies in wave -2 and before the workload, which rolls out only once it succeeds; after is
a PostSync hook, once the new version is up. Each is deleted before its next run, so the last one's logs stay until
then; it is tried three times at most and stopped after an hour.
*/ -}}

{{- define "lib-app.release" }}
{{- with .Values.release }}
{{- with .before }}
{{- include "lib-app.release-job" (dict "root" $ "step" "before" "run" . "hook" "Sync") }}
{{- end }}
{{- with .after }}
{{- include "lib-app.release-job" (dict "root" $ "step" "after" "run" . "hook" "PostSync") }}
{{- end }}
{{- end }}
{{- end -}}

{{- define "lib-app.release-job" }}
{{- $root := .root }}
{{- $name := printf "%s-%s" $root.Values.name .step }}
{{- $values := omit $root.Values "command" "args" "probes" "port" "storage" "pool" }}
{{- with .run.command }}
{{- $_ := set $values "command" . }}
{{- end }}
{{- with .run.args }}
{{- $_ := set $values "args" . }}
{{- end }}
---
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ $name | quote }}
  namespace: {{ $root.Release.Namespace | quote }}
  labels:
    {{- include "lib-app.release-labels" (dict "root" $root "instance" $name) | nindent 4 }}
  annotations:
    argocd.argoproj.io/hook: {{ .hook | quote }}
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
    {{- if eq .step "before" }}
    argocd.argoproj.io/sync-wave: "-1"
    {{- end }}
spec:
  backoffLimit: 2
  activeDeadlineSeconds: 3600
  template:
    metadata:
      labels:
        {{- include "lib-app.release-labels" (dict "root" $root "instance" $name) | nindent 8 }}
    spec:
      restartPolicy: Never
      {{- include "lib-app.pod" (dict "Values" $values) | nindent 6 }}
{{- end -}}

{{- define "lib-app.release-labels" -}}
app.kubernetes.io/name: {{ .root.Values.name | quote }}
app.kubernetes.io/instance: {{ .instance | quote }}
app.kubernetes.io/part-of: {{ .root.Values.client | quote }}
app.kubernetes.io/component: "release"
platform/client: {{ .root.Values.client | quote }}
platform/env: {{ .root.Values.environment | quote }}
{{- include "lib-app.labels-elevated" .root }}
{{- end -}}
