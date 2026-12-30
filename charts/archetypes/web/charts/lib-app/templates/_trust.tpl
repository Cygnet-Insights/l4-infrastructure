{{- /*
The zone's trust, one projected volume the pod mounts read-only at /etc/platform/trust: the zone's bundle, ConfigMap
platform-trust, whole (ca.crt and truststore.p12); the zone's internal CA alone, ConfigMap platform-internal, as
internal.crt; and for each need, the root its service's module brings, ConfigMap platform-root-<service>, as
roots/<service>.crt. Each file holding one certificate serves a client that reads only the first of a file it is
given. The last two are optional: a service the internal CA signs brings no root of its own, and a zone keeps
internal.crt beside its bundle. Whichever file a need's ca_file names is there.
*/ -}}

{{- define "lib-app.trust" -}}
- name: platform-trust
  projected:
    sources:
      - configMap:
          name: platform-trust
      - configMap:
          name: platform-internal
          optional: true
          items:
            - key: ca.crt
              path: internal.crt
      {{- range .Values.needs }}
      - configMap:
          name: {{ printf "platform-root-%s" .name | quote }}
          optional: true
          items:
            - key: ca.crt
              path: {{ printf "roots/%s.crt" .name | quote }}
      {{- end }}
{{- end -}}
