{{- /*
A workload's own cloud identity, where its values give one: the egress rules of its NetworkPolicy that reach where
its credentials come from, each endpoint's range on its ports, with the cluster's own ranges left out of a range that
holds them. The cluster binds the workload's ServiceAccount to the identity itself, so the ServiceAccount stays
plain, and only these rules let the workload reach link-local, where a node's credential agent answers. Each rule is
written at the NetworkPolicy's egress depth, so the policy includes it as a list item of its own.
*/ -}}

{{- define "lib-app.cloud-identity-egress" }}
{{- with .Values.cloudIdentity }}
{{- range .endpoints }}
    - to:
        - ipBlock:
            cidr: {{ .cidr }}
            {{- with .except }}
            except:
              {{- range . }}
              - {{ . }}
              {{- end }}
            {{- end }}
      ports:
        {{- range .ports }}
        - port: {{ int . }}
          protocol: TCP
        {{- end }}
{{- end }}
{{- end }}
{{- end -}}
