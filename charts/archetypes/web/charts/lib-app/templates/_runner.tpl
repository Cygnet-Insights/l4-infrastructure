{{- /*
A runner: pods the app creates itself in the Kubernetes API, from the repositories its values list, in a namespace of
their own, which Argo CD makes at the restricted profile, without the environment label, so no data service admits
its pods. The app's own release mounts its pods' token, reaches the API server through a CiliumNetworkPolicy to its
kube-apiserver entity, and counts the runner's namespace as its own (its siblings). The release whose values say
runs, which the runner's own Application syncs into that namespace, renders what the namespace holds and nothing
else: a ResourceQuota and a LimitRange of the values' quota, a NetworkPolicy that denies all but traffic to and from
the app's pods and DNS, and a Role over pods, their logs and exec, Services, claims and ConfigMaps, bound to the app's
ServiceAccount, which holds nothing anywhere else. Its release namespace is the app's, which those two name.
*/ -}}

{{- define "lib-app.runner" -}}
{{- with .Values.runner }}
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: runner
  namespace: {{ .namespace | quote }}
  labels:
    {{- include "lib-app.labels" $ | nindent 4 }}
spec:
  hard:
    pods: {{ .quota.pods | quote }}
    requests.cpu: {{ .quota.cpu | quote }}
    requests.memory: {{ .quota.memory | quote }}
    limits.cpu: {{ .quota.cpu | quote }}
    limits.memory: {{ .quota.memory | quote }}
---
apiVersion: v1
kind: LimitRange
metadata:
  name: runner
  namespace: {{ .namespace | quote }}
  labels:
    {{- include "lib-app.labels" $ | nindent 4 }}
spec:
  limits:
    - type: Container
      default:
        cpu: 500m
        memory: 512Mi
      defaultRequest:
        cpu: 100m
        memory: 128Mi
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: runner-pods
  namespace: {{ .namespace | quote }}
  labels:
    {{- include "lib-app.labels" $ | nindent 4 }}
spec:
  podSelector: {}
  policyTypes:
    - Ingress
    - Egress
  ingress:
    - from:
        - podSelector: {}
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: {{ $.Release.Namespace | quote }}
          podSelector:
            matchLabels:
              {{- include "lib-app.policy-selector" $ | nindent 14 }}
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
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: {{ $.Release.Namespace | quote }}
          podSelector:
            matchLabels:
              {{- include "lib-app.policy-selector" $ | nindent 14 }}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: {{ printf "%s-runner" $.Values.name | quote }}
  namespace: {{ .namespace | quote }}
  labels:
    {{- include "lib-app.labels" $ | nindent 4 }}
rules:
  - apiGroups: [""]
    resources: [pods, pods/log, services, persistentvolumeclaims, configmaps]
    verbs: [get, list, watch, create, update, patch, delete]
  - apiGroups: [""]
    resources: [pods/exec]
    verbs: [create, get]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: {{ printf "%s-runner" $.Values.name | quote }}
  namespace: {{ .namespace | quote }}
  labels:
    {{- include "lib-app.labels" $ | nindent 4 }}
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: {{ printf "%s-runner" $.Values.name | quote }}
subjects:
  - kind: ServiceAccount
    name: {{ $.Values.name | quote }}
    namespace: {{ $.Release.Namespace | quote }}
{{- end }}
{{- end -}}

{{- define "lib-app.runner-api" -}}
{{- if index .Values "runner" }}
---
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  {{- include "lib-app.metadata-first" (list $ (printf "%s-api" $.Values.name)) | nindent 2 }}
spec:
  endpointSelector:
    matchLabels:
      {{- include "lib-app.policy-selector" $ | nindent 6 }}
  egress:
    - toEntities:
        - kube-apiserver
      toPorts:
        - ports:
            - port: "443"
              protocol: TCP
            - port: "6443"
              protocol: TCP
{{- end }}
{{- end -}}
