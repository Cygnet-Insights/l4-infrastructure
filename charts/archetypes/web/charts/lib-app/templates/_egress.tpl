{{- /*
The workload's CiliumNetworkPolicy, for egress hosts that open by name, which the values give only where the zone's
network policy enforces names: DNS to cluster DNS through Cilium's proxy, which learns the addresses each name
resolves to, then each set of names on its ports, an exact name by matchName and every name under one by matchPattern.
A cloud provider's own hosts, which platform.yaml declares the workload depends on, open in a policy of their own,
labelled platform/egress: provider, so the policy check passes those names and nothing else. Neither has an ingress
section, so the NetworkPolicy alone governs ingress, and Cilium unites their egress allows with that policy's.
*/ -}}

{{- define "lib-app.egress" }}
{{- with .Values.egress }}
{{- with .names }}
---
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  {{- include "lib-app.metadata-first" (list $ (printf "%s-egress" $.Values.name)) | nindent 2 }}
spec:
  endpointSelector:
    matchLabels:
      {{- include "lib-app.policy-selector" $ | nindent 6 }}
  egress:
    {{- include "lib-app.egress-dns" $ | nindent 4 }}
    {{- range . }}
    - toFQDNs:
        {{- range .names }}
        - matchName: {{ . | quote }}
        {{- end }}
        {{- range .patterns }}
        - matchPattern: {{ . | quote }}
        {{- end }}
      toPorts:
        - ports:
            {{- range .ports }}
            - port: {{ . | quote }}
              protocol: TCP
            {{- end }}
    {{- end }}
{{- end }}
{{- with .providers }}
---
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: {{ printf "%s-egress-provider" $.Values.name | quote }}
  namespace: {{ $.Release.Namespace | quote }}
  labels:
    {{- include "lib-app.labels" $ | nindent 4 }}
    platform/egress: "provider"
  {{- with $.Values.release }}
  {{- if .before }}
  annotations:
    argocd.argoproj.io/sync-wave: "-2"
  {{- end }}
  {{- end }}
spec:
  endpointSelector:
    matchLabels:
      {{- include "lib-app.policy-selector" $ | nindent 6 }}
  egress:
    {{- include "lib-app.egress-dns" $ | nindent 4 }}
    {{- range . }}
    - toFQDNs:
        {{- range .names }}
        - matchName: {{ . | quote }}
        {{- end }}
      toPorts:
        - ports:
            {{- range .ports }}
            - port: {{ . | quote }}
              protocol: TCP
            {{- end }}
    {{- end }}
{{- end }}
{{- end }}
{{- end -}}

{{- /* The DNS rule each egress policy opens first: lookups to cluster DNS through Cilium's proxy, which learns names. */ -}}
{{- define "lib-app.egress-dns" -}}
- toEndpoints:
    - matchLabels:
        k8s:io.kubernetes.pod.namespace: kube-system
        k8s:k8s-app: kube-dns
  toPorts:
    - ports:
        - port: "53"
          protocol: ANY
      rules:
        dns:
          - matchPattern: "*"
{{- end -}}
