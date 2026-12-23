{{- /*
How the platform's Prometheus scrapes a workload whose values name metrics: a ServiceMonitor of the workload's name,
labelled release: kube-prometheus-stack, which the observability service's Prometheus selects in every namespace, over
the workload's own Service alone, by its port's name and the path given; a stateful workload's routes' Service,
<name>-http, carries the same labels and its http port, so the monitor keeps the Service of the workload's name and the
pods are scraped once. The network policy's rule admits Prometheus's namespace, monitoring, on that port alone. Without
metrics in the values, neither renders.
*/ -}}

{{- define "lib-app.servicemonitor" }}
{{- with .Values.metrics }}
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: {{ $.Values.name | quote }}
  namespace: {{ $.Release.Namespace | quote }}
  labels:
    {{- include "lib-app.labels" $ | nindent 4 }}
    release: kube-prometheus-stack
spec:
  selector:
    matchLabels:
      {{- include "lib-app.selector" $ | nindent 6 }}
  endpoints:
    - port: {{ .port | quote }}
      path: {{ .path | quote }}
      relabelings:
        - sourceLabels: [__meta_kubernetes_service_name]
          regex: {{ $.Values.name | quote }}
          action: keep
{{- end }}
{{- end -}}

{{- define "lib-app.metrics-ingress" }}
{{- with .Values.metrics }}
    - ports:
        - port: {{ .port | quote }}
          protocol: TCP
      from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: monitoring
{{- end }}
{{- end -}}
