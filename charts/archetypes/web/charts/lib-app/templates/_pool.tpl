{{- /*
A workload's node pool: its pods select the pool's nodes by platform/pool and tolerate the taint the zone puts on them,
so they run there and nothing else does; where the pool's nodes carry an accelerator, each pod's container requests
one of its devices beside its own resources. A release step runs on the zone's workers (_release.tpl).
*/ -}}

{{- define "lib-app.pod-pool" -}}
{{- with .Values.pool }}
nodeSelector:
  platform/pool: {{ .name | quote }}
tolerations:
  - key: platform/pool
    operator: Equal
    value: {{ .name | quote }}
    effect: NoSchedule
{{- end }}
{{- end -}}

{{- define "lib-app.resources" -}}
{{- $resources := dict }}
{{- with .Values.resources }}
{{- $resources = deepCopy . }}
{{- end }}
{{- with .Values.pool }}
{{- with .resource }}
{{- $limits := dict }}
{{- with get $resources "limits" }}
{{- $limits = deepCopy . }}
{{- end }}
{{- $_ := set $limits . 1 }}
{{- $_ := set $resources "limits" $limits }}
{{- end }}
{{- end }}
{{- with $resources }}
{{- toYaml . }}
{{- end }}
{{- end -}}
