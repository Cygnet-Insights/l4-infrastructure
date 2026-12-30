{{- /*
The pod every archetype runs: the workload's own ServiceAccount, the image with its command and arguments when the
values give them, the restricted security profile as the values' runAs user and group, which own its volumes too
(root in a user namespace of its own, and its capabilities, as _elevated.tpl says), with
a read-only root, an emptyDir at /tmp and one at each writable path, each seeded path filled first by an init container
of the same image copying the image's own files there with its own cp, under the same profile, probes and resources
as resolved (an httpGet saying hostHeader: domain sending the workload's first domain as Host), literal env first, then each need's secret keys as <SERVICE>_<KEY> variables, then each need's
variables of the app's own names, read from the keys its template renders into the need's Secret, then each of the
app's own secrets' env keys as the variables of their own names, then the zone trust bundle: the trust volume (_trust.tpl)
mounted read-only at /etc/platform/trust, its ca.crt the bundle, with the variables OpenSSL, libpq, boto3 and requests read their roots from naming
it, so every client verifies the data services' certificates, and with trust.jvm JAVA_TOOL_OPTIONS naming the PKCS#12
store beside it, truststore.p12, for a JVM that reads no PEM. Those names are reserved: an env entry, a need's
variable or a secret's key taking one, or one another already takes, fails the render. An app secret's files arrive
read-only at their path, its listed keys alone, readable by the pod's group. Service links stay off, since their
variables would collide. The configuration files arrive read-only at their paths (_files.tpl). A workload naming a
node pool runs on its nodes, requesting one of their devices where they carry an accelerator (_pool.tpl). A served
pod, one with a port, sleeps five seconds before its container is told to stop, while its endpoints leave the Service
and the gateway, so no request reaches it mid-stop, its grace period thirty-five seconds to hold that and the usual
thirty. Node.js's NODE_EXTRA_CA_CERTS names the bundle too, unless the workload names that variable itself.
*/ -}}

{{- define "lib-app.pod" -}}
serviceAccountName: {{ .Values.name | quote }}
enableServiceLinks: false
{{- if .Values.port }}
terminationGracePeriodSeconds: 35
{{- end }}
{{- include "lib-app.pod-elevated" . }}
{{- include "lib-app.pod-pool" . }}
securityContext:
  runAsNonRoot: {{ include "lib-app.nonroot" . }}
  runAsUser: {{ int .Values.runAs.uid }}
  runAsGroup: {{ int .Values.runAs.gid }}
  fsGroup: {{ int .Values.runAs.gid }}
  fsGroupChangePolicy: OnRootMismatch
  seccompProfile:
    type: RuntimeDefault
{{- $seeded := list }}
{{- range $index, $entry := .Values.writable }}
{{- if $entry.seed }}
{{- $seeded = append $seeded $index }}
{{- end }}
{{- end }}
{{- with $seeded }}
initContainers:
  {{- range $index := . }}
  - name: {{ printf "seed-%d" $index | quote }}
    image: {{ $.Values.image | quote }}
    command:
      - cp
      - -R
      - {{ printf "%s/." (index $.Values.writable $index).path | quote }}
      - /etc/platform/seed
    {{- with $.Values.resources }}
    resources:
      {{- toYaml . | nindent 6 }}
    {{- end }}
    securityContext:
      {{- include "lib-app.containersecurity" $ | nindent 6 }}
    volumeMounts:
      - name: {{ printf "writable-%d" $index | quote }}
        mountPath: /etc/platform/seed
  {{- end }}
{{- end }}
containers:
  - name: {{ .Values.name | quote }}
    image: {{ .Values.image | quote }}
    {{- with .Values.command }}
    command:
      {{- toYaml . | nindent 6 }}
    {{- end }}
    {{- with .Values.args }}
    args:
      {{- toYaml . | nindent 6 }}
    {{- end }}
    {{- with .Values.port }}
    lifecycle:
      preStop:
        sleep:
          seconds: 5
    ports:
      - name: http
        containerPort: {{ int . }}
        protocol: TCP
      {{- range $.Values.ports }}
      - name: {{ .name }}
        containerPort: {{ int .port }}
        protocol: {{ .protocol }}
      {{- end }}
    {{- end }}
    {{- with .Values.probes }}
    {{- with .liveness }}
    livenessProbe:
      {{- include "lib-app.probe" (dict "root" $ "probe" .) | nindent 6 }}
    {{- end }}
    {{- with .readiness }}
    readinessProbe:
      {{- include "lib-app.probe" (dict "root" $ "probe" .) | nindent 6 }}
    {{- end }}
    {{- with .startup }}
    startupProbe:
      {{- include "lib-app.probe" (dict "root" $ "probe" .) | nindent 6 }}
    {{- end }}
    {{- end }}
    {{- with include "lib-app.resources" . }}
    resources:
      {{- . | nindent 6 }}
    {{- end }}
    {{- with include "lib-app.env" . }}
    {{- . | nindent 4 }}
    {{- end }}
    securityContext:
      {{- include "lib-app.containersecurity" . | nindent 6 }}
    volumeMounts:
      - name: tmp
        mountPath: /tmp
      - name: platform-trust
        mountPath: /etc/platform/trust
        readOnly: true
      {{- with .Values.storage }}
      - name: data
        mountPath: {{ .mountPath | quote }}
      {{- end }}
      {{- range $index, $entry := .Values.writable }}
      - name: {{ printf "writable-%d" $index | quote }}
        mountPath: {{ $entry.path | quote }}
      {{- end }}
      {{- range $own := .Values.secrets }}
      {{- with $own.files }}
      - name: {{ printf "secret-%s" $own.name | quote }}
        mountPath: {{ .path | quote }}
        readOnly: true
      {{- end }}
      {{- end }}
      {{- include "lib-app.files-mounts" . }}
volumes:
  - name: tmp
    emptyDir: {}
  {{- include "lib-app.trust" . | nindent 2 }}
  {{- range $index, $entry := .Values.writable }}
  - name: {{ printf "writable-%d" $index | quote }}
    emptyDir: {}
  {{- end }}
  {{- range $own := .Values.secrets }}
  {{- with $own.files }}
  - name: {{ printf "secret-%s" $own.name | quote }}
    secret:
      secretName: {{ printf "%s-%s" $.Values.name $own.name | quote }}
      defaultMode: 288
      items:
        {{- range $key := .keys }}
        - key: {{ $key | quote }}
          path: {{ $key | quote }}
        {{- end }}
  {{- end }}
  {{- end }}
  {{- include "lib-app.files-volumes" . }}
{{- end -}}

{{- /* A probe as resolved; an httpGet saying hostHeader: domain sends the workload's first domain as Host instead. */ -}}
{{- define "lib-app.probe" -}}
{{- $probe := .probe -}}
{{- with $probe.httpGet -}}
{{- if .hostHeader -}}
{{- if not $.root.Values.domains -}}
{{- fail "lib-app: a probe's hostHeader: domain needs the workload to have a domain" -}}
{{- end -}}
{{- $get := omit . "hostHeader" -}}
{{- $_ := set $get "httpHeaders" (list (dict "name" "Host" "value" (first $.root.Values.domains))) -}}
{{- $probe = set (omit $probe "httpGet") "httpGet" $get -}}
{{- end -}}
{{- end -}}
{{- toYaml $probe -}}
{{- end -}}

{{- define "lib-app.containersecurity" -}}
{{ include "lib-app.escalation" . }}
readOnlyRootFilesystem: true
{{ include "lib-app.dropped" . }}
{{- end -}}

{{- define "lib-app.env" -}}
{{- $trust := list "SSL_CERT_FILE" "PGSSLROOTCERT" "AWS_CA_BUNDLE" "REQUESTS_CA_BUNDLE" -}}
{{- $jvm := false -}}
{{- with .Values.trust }}
{{- $jvm = .jvm }}
{{- end }}
{{- $taken := dict -}}
{{- range $trust }}
{{- $_ := set $taken . true }}
{{- end }}
{{- if $jvm }}
{{- $_ := set $taken "JAVA_TOOL_OPTIONS" true }}
{{- end }}
env:
{{- range $name, $value := .Values.env }}
  {{- if hasKey $taken $name }}
  {{- fail (printf "lib-app: variable %s belongs to the zone trust bundle; give the entry another name" $name) }}
  {{- end }}
  {{- $_ := set $taken $name true }}
  - name: {{ $name | quote }}
    value: {{ $value | quote }}
{{- end }}
{{- range $need := .Values.needs }}
{{- range $key := $need.keys }}
  {{- $variable := printf "%s_%s" $need.name $key | upper | replace "-" "_" }}
  {{- if hasKey $taken $variable }}
  {{- fail (printf "lib-app: variable %s is taken; %s's %s reads into it" $variable $need.name $key) }}
  {{- end }}
  {{- $_ := set $taken $variable true }}
  - name: {{ $variable | quote }}
    valueFrom:
      secretKeyRef:
        name: {{ printf "%s-%s" $.Values.name $need.name | quote }}
        key: {{ $key | quote }}
{{- end }}
{{- end }}
{{- range $need := .Values.needs }}
{{- range $variable, $template := $need.env }}
  {{- if hasKey $taken $variable }}
  {{- fail (printf "lib-app: variable %s is taken; %s's template of that name reads into it" $variable $need.name) }}
  {{- end }}
  {{- $_ := set $taken $variable true }}
  - name: {{ $variable | quote }}
    valueFrom:
      secretKeyRef:
        name: {{ printf "%s-%s" $.Values.name $need.name | quote }}
        key: {{ $variable | quote }}
{{- end }}
{{- end }}
{{- range $own := .Values.secrets }}
{{- range $key := $own.env }}
  {{- if hasKey $taken $key }}
  {{- fail (printf "lib-app: variable %s is taken; %s's key of that name reads into it" $key $own.name) }}
  {{- end }}
  {{- $_ := set $taken $key true }}
  - name: {{ $key | quote }}
    valueFrom:
      secretKeyRef:
        name: {{ printf "%s-%s" $.Values.name $own.name | quote }}
        key: {{ $key | quote }}
{{- end }}
{{- end }}
{{- range $trust }}
  - name: {{ . | quote }}
    value: /etc/platform/trust/ca.crt
{{- end }}
{{- if not (hasKey $taken "NODE_EXTRA_CA_CERTS") }}
  - name: "NODE_EXTRA_CA_CERTS"
    value: /etc/platform/trust/ca.crt
{{- end }}
{{- if $jvm }}
  - name: "JAVA_TOOL_OPTIONS"
    value: "-Djavax.net.ssl.trustStore=/etc/platform/trust/truststore.p12 -Djavax.net.ssl.trustStoreType=PKCS12"
{{- end }}
{{- end -}}
