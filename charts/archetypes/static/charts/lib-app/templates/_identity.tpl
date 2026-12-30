{{- /*
The workload's identity and secrets: a plain ServiceAccount named for it, which the landing zone binds to an
identity below the chart, and one ExternalSecret per need, reading {client}/{env}/{service} from ClusterSecretStore
platform into the Secret {workload}-{service} every minute, a need's env rendered into the same Secret beside the
service's keys, each its template over them (External Secrets' engine v2, merged), and one per secret of the app's
own, reading {client}/{env}/{name}, the client's, into the Secret {workload}-{name} the same way, and one for the
templated configuration files (_files.tpl). A rotated secret
reaches the running workload because Reloader restarts it when one of the Secrets its annotation names changes. With a
before step, the account and the secrets come a sync wave ahead of it, so its Job finds them.
*/ -}}

{{- define "lib-app.serviceaccount" }}
---
apiVersion: v1
kind: ServiceAccount
metadata:
  {{- include "lib-app.metadata-first" (list . .Values.name) | nindent 2 }}
{{- end -}}

{{- define "lib-app.externalsecrets" -}}
{{- $read := list -}}
{{- range $need := .Values.needs }}
{{- $read = append $read (dict "name" $need.name "templates" $need.env "key" (include "lib-app.need-key" (list $ $need.name))) }}
{{- end }}
{{- range $own := .Values.secrets }}
{{- $read = append $read (dict "name" $own.name "key" (printf "%s/%s/%s" $.Values.client $.Values.environment $own.name)) }}
{{- end }}
{{- range $entry := $read }}
{{- $secret := printf "%s-%s" $.Values.name $entry.name }}
---
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  {{- include "lib-app.metadata-first" (list $ $secret) | nindent 2 }}
spec:
  refreshInterval: 1m
  secretStoreRef:
    kind: ClusterSecretStore
    name: platform
  target:
    name: {{ $secret | quote }}
    creationPolicy: Owner
    {{- with $entry.templates }}
    template:
      engineVersion: v2
      mergePolicy: Merge
      data:
        {{- range $variable, $template := . }}
        {{ $variable }}: {{ $template | quote }}
        {{- end }}
    {{- end }}
  dataFrom:
    - extract:
        key: {{ $entry.key | quote }}
{{- end }}
{{- include "lib-app.files-externalsecret" . }}
{{- end -}}

{{- /*
The annotations naming the need Secrets, the app's own and its rendered files', sorted, and its files' ConfigMap, for
Reloader on a Deployment, StatefulSet or canary's Rollout; on a Rollout, Reloader restarts its pods in place rather
than changing its template, which would start a canary.
*/ -}}
{{- define "lib-app.reload" -}}
{{- $secrets := list -}}
{{- range $need := .Values.needs -}}
{{- $secrets = append $secrets (printf "%s-%s" $.Values.name $need.name) -}}
{{- end -}}
{{- range $own := .Values.secrets -}}
{{- $secrets = append $secrets (printf "%s-%s" $.Values.name $own.name) -}}
{{- end -}}
{{- $files := include "lib-app.files-kinds" . -}}
{{- if contains "template" $files -}}
{{- $secrets = append $secrets (printf "%s.templates" .Values.name) -}}
{{- end -}}
{{- if or $secrets (contains "plain" $files) -}}
annotations:
{{- if .Values.rollout }}
  reloader.stakater.com/rollout-strategy: "restart"
{{- end }}
{{- with $secrets }}
  secret.reloader.stakater.com/reload: {{ sortAlpha . | join "," | quote }}
{{- end }}
{{- if contains "plain" $files }}
  configmap.reloader.stakater.com/reload: {{ printf "%s.files" $.Values.name | quote }}
{{- end }}
{{- end -}}
{{- end -}}

{{- /*
Where a need's credential is in the store: {client}/{env}/{service}, or for a preview's release the service's
read-only credential beside it, {client}/{env}/{service}-read, so a preview reads the environment's data and writes
none of it. Its own secrets stay the environment's.
*/ -}}
{{- define "lib-app.need-key" -}}
{{- $root := index . 0 }}
{{- $suffix := "" }}
{{- if $root.Values.preview }}
{{- $suffix = "-read" }}
{{- end }}
{{- printf "%s/%s/%s%s" $root.Values.client $root.Values.environment (index . 1) $suffix }}
{{- end -}}

{{- /*
What a preview's release leaves out of its values, whichever file gives them, a client's own included: the release
steps and the canary its environment runs, the routes and the namespaces of other workloads, which it has none of, and
the rightsizing its environment's recommender reads.
*/ -}}
{{- define "lib-app.previewed" -}}
{{- if .Values.preview }}
{{- range list "release" "rollout" "routes" "routed" "siblings" "rightsizing" }}
{{- $_ := unset $.Values . }}
{{- end }}
{{- end }}
{{- end -}}

{{- /*
A preview's namespace, its release's own, so removing the preview's Application removes it: the environment's label,
which the data services' policies and the registry's pull Secret read as the environment's namespaces do, the
restricted pod security level, and platform/preview, which says whose it is.
*/ -}}
{{- define "lib-app.preview-namespace" -}}
{{- if .Values.preview }}
---
apiVersion: v1
kind: Namespace
metadata:
  name: {{ .Release.Namespace | quote }}
  labels:
    platform/environment: {{ .Values.environment | quote }}
    platform/preview: "true"
    pod-security.kubernetes.io/enforce: restricted
{{- end }}
{{- end -}}
