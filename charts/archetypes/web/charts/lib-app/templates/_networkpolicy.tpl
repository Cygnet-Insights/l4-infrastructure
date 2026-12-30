{{- /*
The workload's NetworkPolicy: deny-all in both directions, then egress to cluster DNS, to its own namespace and to
each need's ports at its destination, the service's pods in the data namespace or, for one outside the cluster, the
zone's data network, and for a need behind Gateway platform to the ingress's proxies, its peer, where the ingress
polices it; a workload with domains reaches those proxies too, as its gateway value says, so it calls its own domains.
Egress hosts opened as addresses reach any address but the zone's own ranges and link-local, on their ports; a
workload with an identity of its own reaches where its credentials come from too (_cloudidentity.tpl).
Ingress, given (dict "root" $ "ingress" mode): public opens the http port to any peer, since a gateway's traffic need
not carry an identity a selector can match; namespace opens it to the namespace; none opens nothing. Each named port
opens to the namespace alone, whatever the mode, and the metrics port to Prometheus's namespace too. The environment's
other namespaces, siblings, count as the workload's own: it reaches them, and they reach it where its namespace does.
With release steps it holds their Jobs' pods too, selecting the workload's name alone.
*/ -}}

{{- define "lib-app.networkpolicy" }}
{{- $root := .root }}
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  {{- include "lib-app.metadata-first" (list $root $root.Values.name) | nindent 2 }}
spec:
  podSelector:
    matchLabels:
      {{- include "lib-app.policy-selector" $root | nindent 6 }}
  policyTypes:
    - Ingress
    - Egress
  {{- if or (ne .ingress "none") $root.Values.ports $root.Values.metrics }}
  ingress:
    {{- if ne .ingress "none" }}
    - ports:
        - port: http
          protocol: TCP
      {{- if eq .ingress "namespace" }}
      from:
        - podSelector: {}
        {{- with $root.Values.siblings }}
        {{- include "lib-app.siblings" $root | nindent 8 }}
        {{- end }}
      {{- end }}
    {{- end }}
    {{- with $root.Values.ports }}
    - ports:
        {{- range . }}
        - port: {{ .name }}
          protocol: {{ .protocol }}
        {{- end }}
      from:
        - podSelector: {}
        {{- with $root.Values.siblings }}
        {{- include "lib-app.siblings" $root | nindent 8 }}
        {{- end }}
    {{- end }}
    {{- include "lib-app.metrics-ingress" $root }}
  {{- end }}
  egress:
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
      ports:
        - port: 53
          protocol: UDP
        - port: 53
          protocol: TCP
    - to:
        - podSelector: {}
        {{- with $root.Values.siblings }}
        {{- include "lib-app.siblings" $root | nindent 8 }}
        {{- end }}
    {{- range $root.Values.needs }}
    - to:
        {{- if eq .to.kind "network" }}
        - ipBlock:
            cidr: {{ .to.cidr }}
        {{- else }}
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: {{ .to.namespace }}
          podSelector:
            matchLabels:
              {{- toYaml .to.labels | nindent 14 }}
        {{- end }}
      ports:
        {{- range .ports }}
        - port: {{ int . }}
          protocol: TCP
        {{- end }}
    {{- with .peer }}
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: {{ .namespace }}
          podSelector:
            matchLabels:
              {{- toYaml .labels | nindent 14 }}
      ports:
        - port: {{ int .port }}
          protocol: TCP
    {{- end }}
    {{- end }}
    {{- with $root.Values.gateway }}
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: {{ .namespace }}
          podSelector:
            matchLabels:
              {{- toYaml .labels | nindent 14 }}
      ports:
        - port: {{ int .port }}
          protocol: TCP
    {{- end }}
    {{- with $root.Values.egress }}
    {{- with .addresses }}
    - to:
        - ipBlock:
            cidr: 0.0.0.0/0
            except:
              {{- range .except }}
              - {{ . }}
              {{- end }}
      ports:
        {{- range .ports }}
        - port: {{ int . }}
          protocol: TCP
        {{- end }}
    {{- end }}
    {{- end }}
    {{- include "lib-app.cloud-identity-egress" $root }}
{{- end -}}
