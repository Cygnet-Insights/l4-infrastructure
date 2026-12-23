{{- /*
What a workload holds beyond the restricted profile, each only where its values say so. runAs uid 0, root, runs the
pod in a user namespace of its own, hostUsers false, where root is an unprivileged user of the node's and runAsNonRoot
is false; the capabilities runAs lists are added back after every one is dropped, for an init that changes owners and
drops to another user, which only a namespace at the baseline profile admits. siblings are the environment's other
namespaces, which the workload's NetworkPolicy treats as its own: it reaches them and admits them. A workload with a
runner mounts its ServiceAccount's token, which its Role in the runner's namespace grants, from the release of its
values with runs, which the runner's Application syncs (_runner.tpl). A privileged
workload's pod runs in RuntimeClass sandbox, the zone's VM sandbox, its containers privileged and free to escalate
inside that virtual machine alone, without a token, labelled platform/privileged: sandbox.
*/ -}}

{{- define "lib-app.pod-elevated" -}}
{{- if eq (int .Values.runAs.uid) 0 }}
hostUsers: false
{{- end }}
{{- if index .Values "runner" }}
automountServiceAccountToken: true
{{- end }}
{{- if .Values.privileged }}
runtimeClassName: sandbox
automountServiceAccountToken: false
{{- end }}
{{- end -}}

{{- define "lib-app.escalation" -}}
{{- if .Values.privileged -}}
privileged: true
allowPrivilegeEscalation: true
{{- else -}}
allowPrivilegeEscalation: false
{{- end -}}
{{- end -}}

{{- define "lib-app.labels-elevated" -}}
{{- if .Values.privileged }}
platform/privileged: sandbox
{{- end }}
{{- end -}}

{{- define "lib-app.nonroot" -}}
{{- ne (int .Values.runAs.uid) 0 -}}
{{- end -}}

{{- define "lib-app.dropped" -}}
capabilities:
  drop:
    - ALL
  {{- with index .Values.runAs "capabilities" }}
  add:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end -}}

{{- define "lib-app.siblings" -}}
{{- range .Values.siblings }}
- namespaceSelector:
    matchLabels:
      kubernetes.io/metadata.name: {{ . }}
{{- end }}
{{- end -}}
