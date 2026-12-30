{{- /*
A sign-in in front of a web or static workload's domain, its values' signIn: oauth2-proxy in Deployment
<name>-sign-in beside the workload, its domain's route going to Service <name>-sign-in, and the workload's port open
to its own namespace alone, so nothing outside passes the proxy by. The proxy signs a person in at the issuer and
passes them on to the workload's Service only if the emails, or the groups, admit them; its issuer, client and cookie
secret come from {client}/{env}/sign-in through ExternalSecret <name>-sign-in, refreshed every minute, Reloader
restarting it when they change. It trusts the zone trust bundle, so it verifies the issuer's certificate, reads no
forwarded header, sends the workload no credential, and asks no consent of a person each time, so the broker shows
its approval page only where it is set to. Its egress reaches the cluster's DNS, the workload, the
ingress's proxies where the zone's names resolve to them, the zone's login broker's own pods where the values name
it, since a gateway that judges a client at the backend sees the broker as the destination, and any other address
but the zone's own on 443, the issuer's.
*/ -}}

{{- define "lib-app.sign-in" }}
{{- $name := printf "%s-sign-in" .Values.name }}
{{- $signIn := .Values.signIn }}
{{- $store := printf "%s/%s/sign-in" .Values.client .Values.environment }}
{{- $labels := dict "app.kubernetes.io/name" $name "app.kubernetes.io/instance" $name }}
---
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  {{- include "lib-app.metadata" (list . $name) | nindent 2 }}
spec:
  refreshInterval: 1m
  secretStoreRef:
    kind: ClusterSecretStore
    name: platform
  target:
    name: {{ $name | quote }}
    creationPolicy: Owner
  data:
    {{- range $variable, $property := dict "OAUTH2_PROXY_OIDC_ISSUER_URL" "issuer" "OAUTH2_PROXY_CLIENT_ID" (printf "%s-client-id" .Values.name) "OAUTH2_PROXY_CLIENT_SECRET" (printf "%s-client-secret" .Values.name) "OAUTH2_PROXY_COOKIE_SECRET" (printf "%s-cookie-secret" .Values.name) }}
    - secretKey: {{ $variable }}
      remoteRef:
        key: {{ $store | quote }}
        property: {{ $property | quote }}
    {{- end }}
{{- with $signIn.emails }}
---
apiVersion: v1
kind: ConfigMap
metadata:
  {{- include "lib-app.metadata" (list $ $name) | nindent 2 }}
data:
  emails: {{ printf "%s\n" (join "\n" .) | quote }}
{{- end }}
---
apiVersion: apps/v1
kind: Deployment
metadata:
  {{- include "lib-app.metadata" (list . $name) | nindent 2 }}
  annotations:
    secret.reloader.stakater.com/reload: {{ $name | quote }}
spec:
  replicas: 2
  selector:
    matchLabels:
      {{- toYaml $labels | nindent 6 }}
  template:
    metadata:
      labels:
        {{- toYaml $labels | nindent 8 }}
        app.kubernetes.io/part-of: {{ .Values.client | quote }}
        platform/client: {{ .Values.client | quote }}
        platform/env: {{ .Values.environment | quote }}
    spec:
      automountServiceAccountToken: false
      enableServiceLinks: false
      securityContext:
        runAsNonRoot: true
        runAsUser: 65532
        runAsGroup: 65532
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: proxy
          image: {{ $signIn.image | quote }}
          args:
            - --http-address=0.0.0.0:4180
            - --provider=oidc
            - {{ printf "--upstream=http://%s.%s.svc.cluster.local:80/" .Values.name .Release.Namespace | quote }}
            - {{ printf "--redirect-url=https://%s/oauth2/callback" (first .Values.domains) | quote }}
            - --scope=openid email profile groups
            - --code-challenge-method=S256
            - --cookie-secure=true
            - --skip-provider-button=true
            - --approval-prompt=auto
            - --pass-basic-auth=false
            - --provider-ca-file=/etc/platform/trust/ca.crt
            - --ping-path=/ping
            - --ready-path=/ready
            - --silence-ping-logging=true
            {{- if $signIn.emails }}
            - --authenticated-emails-file=/etc/sign-in/emails
            {{- end }}
            {{- with $signIn.groups }}
            - --email-domain=*
            {{- range . }}
            - {{ printf "--allowed-group=%s" . | quote }}
            {{- end }}
            {{- end }}
          envFrom:
            - secretRef:
                name: {{ $name | quote }}
          ports:
            - name: http
              containerPort: 4180
              protocol: TCP
          livenessProbe:
            httpGet: {path: /ping, port: http}
          readinessProbe:
            httpGet: {path: /ready, port: http}
          resources:
            requests: {cpu: 10m, memory: 32Mi}
            limits: {cpu: 200m, memory: 128Mi}
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities:
              drop: [ALL]
          volumeMounts:
            - name: platform-trust
              mountPath: /etc/platform/trust
              readOnly: true
            {{- if $signIn.emails }}
            - name: admitted
              mountPath: /etc/sign-in
              readOnly: true
            {{- end }}
      volumes:
        - name: platform-trust
          configMap:
            name: platform-trust
        {{- if $signIn.emails }}
        - name: admitted
          configMap:
            name: {{ $name | quote }}
        {{- end }}
---
apiVersion: v1
kind: Service
metadata:
  {{- include "lib-app.metadata" (list . $name) | nindent 2 }}
spec:
  selector:
    {{- toYaml $labels | nindent 4 }}
  ports:
    - name: http
      port: 80
      targetPort: http
      protocol: TCP
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  {{- include "lib-app.metadata" (list . $name) | nindent 2 }}
spec:
  podSelector:
    matchLabels:
      {{- toYaml $labels | nindent 6 }}
  policyTypes:
    - Ingress
    - Egress
  ingress:
    - ports:
        - port: http
          protocol: TCP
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
        - podSelector:
            matchLabels:
              {{- include "lib-app.selector" . | nindent 14 }}
      ports:
        - port: http
          protocol: TCP
    {{- with .Values.gateway }}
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
    {{- with $signIn.broker }}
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
    - to:
        - ipBlock:
            cidr: 0.0.0.0/0
            except:
              {{- range $signIn.internal }}
              - {{ . }}
              {{- end }}
      ports:
        - port: 443
          protocol: TCP
{{- end -}}
