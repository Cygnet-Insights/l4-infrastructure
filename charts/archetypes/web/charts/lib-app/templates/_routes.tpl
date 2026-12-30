{{- /*
A domain's routes, given (dict "root" $ "domain" name): one rule per Service of another workload its path prefixes go
to, a PathPrefix match per prefix, on the Service's port 80. Gateway API sends each request to the longest prefix that
matches, whatever the rules' order, so the rule without matches, the workload's own, takes every path no route does.
*/ -}}
{{- define "lib-app.route-rules" }}
{{- $domain := .domain }}
{{- with .root.Values.routes }}
{{- range (index . $domain) }}
    - matches:
        {{- range .paths }}
        - path:
            type: PathPrefix
            value: {{ . | quote }}
        {{- end }}
      backendRefs:
        - name: {{ .service | quote }}
          port: 80
{{- end }}
{{- end }}
{{- end -}}
