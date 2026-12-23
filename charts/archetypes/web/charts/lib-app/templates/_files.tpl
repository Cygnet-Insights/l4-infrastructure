{{- /*
The workload's configuration files, the client's own: each mounted read-only at its path, one file by subPath, a plain
one from ConfigMap <name>.files and a templated one from Secret <name>.templates. The app's kustomization generates
both ConfigMaps from the environment's copies of the files, in the app's namespace. ExternalSecret <name>.templates
renders each templated file, held in ConfigMap <name>.templates, as a template over the workload's secret values under
the names its variables take: each need's keys as <SERVICE>_<KEY>, renamed so as External Secrets reads them, and each
of the app's own secrets' keys under their own names. Their names hold a dot, which no Secret a need or a secret makes
can take.
*/ -}}

{{- /* Which kinds of file the workload has, as words: plain for one from the ConfigMap, template for a rendered one. */ -}}
{{- define "lib-app.files-kinds" -}}
{{- range .Values.files }}{{ if .template }} template{{ else }} plain{{ end }}{{ end }}
{{- end -}}

{{- /* The container's mounts of the files, each its own file at its path. */ -}}
{{- define "lib-app.files-mounts" -}}
{{- range .Values.files }}
      - name: {{ if .template }}"templates"{{ else }}"files"{{ end }}
        mountPath: {{ .path | quote }}
        subPath: {{ .from | quote }}
        readOnly: true
{{- end }}
{{- end -}}

{{- /* The pod's volumes of the files: the ConfigMap of the plain ones, the Secret of the rendered ones. */ -}}
{{- define "lib-app.files-volumes" -}}
{{- $kinds := include "lib-app.files-kinds" . }}
{{- if contains "plain" $kinds }}
  - name: files
    configMap:
      name: {{ printf "%s.files" .Values.name | quote }}
{{- end }}
{{- if contains "template" $kinds }}
  - name: templates
    secret:
      secretName: {{ printf "%s.templates" .Values.name | quote }}
      defaultMode: 288
{{- end }}
{{- end -}}

{{- /* The ExternalSecret rendering the templated files, beside the secrets they read, in their wave. */ -}}
{{- define "lib-app.files-externalsecret" -}}
{{- if contains "template" (include "lib-app.files-kinds" .) }}
{{- $name := printf "%s.templates" .Values.name }}
---
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  {{- include "lib-app.metadata-first" (list . $name) | nindent 2 }}
spec:
  refreshInterval: 1m
  secretStoreRef:
    kind: ClusterSecretStore
    name: platform
  target:
    name: {{ $name | quote }}
    creationPolicy: Owner
    template:
      engineVersion: v2
      templateFrom:
        - configMap:
            name: {{ $name | quote }}
            items:
              {{- range .Values.files }}
              {{- if .template }}
              - key: {{ .from | quote }}
                templateAs: Values
              {{- end }}
              {{- end }}
  dataFrom:
    {{- range $need := .Values.needs }}
    - extract:
        key: {{ include "lib-app.need-key" (list $ $need.name) | quote }}
      rewrite:
        - transform:
            template: {{ printf "%s_{{ .value | upper }}" ($need.name | upper | replace "-" "_") | quote }}
    {{- end }}
    {{- range $own := .Values.secrets }}
    - extract:
        key: {{ printf "%s/%s/%s" $.Values.client $.Values.environment $own.name | quote }}
    {{- end }}
{{- end }}
{{- end -}}
