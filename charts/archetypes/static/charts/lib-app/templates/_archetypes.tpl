{{- /*
The archetypes' entry points: each archetype chart's one template includes its own, and each lists the objects that
archetype is made of, in a fixed order. A web or static workload with domains, or routed, another's domain sending it
paths, admits any peer on its port, since the gateway's traffic need not carry an identity a selector can match; one
with neither, internal, admits its own namespace alone. Each workload's egress hosts that open by name follow its
NetworkPolicy, in a CiliumNetworkPolicy of their own. A stateful workload with domains, or routed, is public the same
way, its routes reaching it through a Service <name>-http on port 80 beside the headless one its StatefulSet names,
whose name and kind can't change under a running workload. A web, static or stateful workload whose values name
metrics gets the ServiceMonitor Prometheus scrapes it by. A web or static workload whose values give rollout runs as a
canary: a Rollout in place of its Deployment, with Service <name>-canary beside its own and its HPA scaling the Rollout
(_rollout.tpl). A web or static workload's preview leaves its release steps, canary, routes and rightsizing out,
whichever values file gives them. A web or static workload whose values give signIn admits its own namespace alone, its domain routing
to the sign-in proxy beside it (_signin.tpl). Every archetype ends in its release steps' Jobs, when the values give
any. A web or worker workload with a runner reaches the API server after its own policies; the release of
its values with runs, which the runner's Application syncs, renders what the runner's namespace holds instead.
*/ -}}

{{- define "lib-app.web" -}}
{{- include "lib-app.previewed" . }}
{{- if .Values.runs }}
{{- include "lib-app.runner" . }}
{{- else }}
{{- include "lib-app.preview-namespace" . }}
{{- include "lib-app.serviceaccount" . }}
{{- include "lib-app.externalsecrets" . }}
{{- include "lib-app.networkpolicy" (dict "root" . "ingress" (ternary "namespace" "public" (or (and (empty .Values.domains) (not .Values.routed)) (not (empty .Values.signIn))))) }}
{{- include "lib-app.egress" . }}
{{- include "lib-app.runner-api" . }}
{{- if .Values.rollout }}
{{- include "lib-app.rollout" . }}
{{- else }}
{{- include "lib-app.deployment" . }}
{{- end }}
{{- include "lib-app.service" (dict "root" . "name" .Values.name "headless" false "named" true) }}
{{- if .Values.rollout }}
{{- include "lib-app.canary-service" . }}
{{- end }}
{{- if .Values.signIn }}
{{- include "lib-app.sign-in" . }}
{{- include "lib-app.httproutes" (dict "root" . "service" (printf "%s-sign-in" .Values.name)) }}
{{- else }}
{{- include "lib-app.httproutes" (dict "root" . "service" .Values.name) }}
{{- end }}
{{- include "lib-app.servicemonitor" . }}
{{- if .Values.rollout }}
{{- include "lib-app.hpa" (dict "root" . "apiVersion" "argoproj.io/v1alpha1" "kind" "Rollout") }}
{{- else }}
{{- include "lib-app.hpa" (dict "root" . "apiVersion" "apps/v1" "kind" "Deployment") }}
{{- end }}
{{- include "lib-app.pdb" . }}
{{- include "lib-app.release" . }}
{{- end }}
{{- end -}}

{{- define "lib-app.static" -}}
{{- include "lib-app.web" . }}
{{- end -}}

{{- define "lib-app.worker" -}}
{{- if .Values.runs }}
{{- include "lib-app.runner" . }}
{{- else }}
{{- include "lib-app.serviceaccount" . }}
{{- include "lib-app.externalsecrets" . }}
{{- include "lib-app.networkpolicy" (dict "root" . "ingress" "none") }}
{{- include "lib-app.egress" . }}
{{- include "lib-app.runner-api" . }}
{{- include "lib-app.deployment" . }}
{{- include "lib-app.hpa" (dict "root" . "apiVersion" "apps/v1" "kind" "Deployment") }}
{{- include "lib-app.scaledobject" . }}
{{- include "lib-app.pdb" . }}
{{- include "lib-app.release" . }}
{{- end }}
{{- end -}}

{{- define "lib-app.cron" -}}
{{- include "lib-app.serviceaccount" . }}
{{- include "lib-app.externalsecrets" . }}
{{- include "lib-app.networkpolicy" (dict "root" . "ingress" "none") }}
{{- include "lib-app.egress" . }}
{{- include "lib-app.cronjob" . }}
{{- include "lib-app.release" . }}
{{- end -}}

{{- define "lib-app.stateful" -}}
{{- $route := printf "%s-http" .Values.name }}
{{- include "lib-app.serviceaccount" . }}
{{- include "lib-app.externalsecrets" . }}
{{- include "lib-app.networkpolicy" (dict "root" . "ingress" (ternary "namespace" "public" (and (empty .Values.domains) (not .Values.routed)))) }}
{{- include "lib-app.egress" . }}
{{- include "lib-app.claims" . }}
{{- include "lib-app.statefulset" . }}
{{- include "lib-app.service" (dict "root" . "name" .Values.name "headless" true "named" true) }}
{{- if or .Values.domains .Values.routed }}
{{- include "lib-app.service" (dict "root" . "name" $route "headless" false "named" false) }}
{{- end }}
{{- include "lib-app.httproutes" (dict "root" . "service" $route) }}
{{- include "lib-app.servicemonitor" . }}
{{- include "lib-app.hpa" (dict "root" . "apiVersion" "apps/v1" "kind" "StatefulSet") }}
{{- include "lib-app.pdb" . }}
{{- include "lib-app.release" . }}
{{- end -}}
