variable "repository" {
  description = "The client repository Argo CD reads: its SSH URL, and whether its host key goes unchecked (a local test server's alone; GitHub's keys ship with Argo CD). The read-only deploy key is never an input: it is read from the store."
  type = object({
    url      = string
    insecure = optional(bool, false)
  })
  validation {
    condition     = can(regex("^(ssh://|git@)", var.repository.url))
    error_message = "Argo CD reads the client repository over SSH, with its deploy key."
  }
}

variable "store_path" {
  description = "Where the store holds the repository's read-only deploy key: the {client}/{env}/gitops path, property ssh_private_key."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9-]+/[a-z0-9-]+/gitops$", var.store_path))
    error_message = "The deploy key lives at {client}/{env}/gitops."
  }
}

variable "root" {
  description = "The root Application: the branch and the path of the environment's root (gitops/envs/<env>/root). Null, as it stays until the platform components' checks have passed on the bare zone, creates none."
  type = object({
    revision = string
    path     = string
  })
  default = null
}

variable "hold" {
  description = "Whether the root Application syncs nothing by itself: a rebuild holds it until the environment's data is restored, so no app starts on an empty store. Holding a running environment pauses its syncs and removes nothing."
  type        = bool
  default     = false
}

variable "sign_in" {
  description = "Publishes Argo CD at host on Gateway platform, signing people in through the issuer as client client_id, its button naming provider_name, what people sign in with: the admins administer and the viewers read, each an email or group:<name>, and nobody else is admitted. Null keeps it unpublished, reached by port-forward."
  type = object({
    host          = string
    issuer        = string
    client_id     = string
    provider_name = optional(string, "single sign-on")
    admins        = list(string)
    viewers       = optional(list(string), [])
  })
  default = null
  validation {
    condition     = var.sign_in == null || length(try(var.sign_in.admins, [])) > 0
    error_message = "Somebody administers: admins names at least one email or group."
  }
  validation {
    condition = var.sign_in == null || alltrue([
      for principal in concat(try(var.sign_in.admins, []), try(var.sign_in.viewers, [])) :
      can(regex("^([A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)+|group:[A-Za-z0-9][A-Za-z0-9._:/-]*)$", principal))
    ])
    error_message = "Each admin and viewer is an email address or group:<name>, with no comma, quote or space."
  }
}

variable "known_hosts" {
  description = "The SSH host key lines of a self-managed forge the repository lives on, as ssh-keyscan prints them, added to the hosted forges' keys Argo CD ships; null where the forge is a hosted one."
  type        = string
  default     = null
}

variable "sign_in_secret" {
  description = "The client secret Argo CD signs in with: the broker's for its argocd client, or the one the client's own issuer gave."
  type        = string
  sensitive   = true
  default     = null
}

variable "chart_repositories" {
  description = "The chart sources project platform may source from: each platform service's pinned chart, by its OCI reference where it has one, which its Application sources at the digest, else its HTTP repository."
  type        = list(string)
  default = [
    "https://kubernetes.github.io/autoscaler",
    "oci://ghcr.io/argoproj/argo-helm/argo-rollouts",
    "oci://ghcr.io/kyverno/charts/kyverno",
    "oci://ghcr.io/opencost/charts/opencost",
    "oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack",
    "oci://ghcr.io/victoriametrics/helm-charts/victoria-logs-collector",
    "oci://ghcr.io/victoriametrics/helm-charts/victoria-logs-single",
    "oci://ghcr.io/vmware-tanzu/charts/velero",
    "oci://quay.io/cilium/charts/tetragon",
  ]
}

variable "platform_namespaces" {
  description = "The namespaces projects workloads and custom may never deploy into, whatever else they allow: the zone's and the platform services'."
  type        = list(string)
  default = [
    "argo-rollouts", "argocd", "audit", "cert-manager", "cis-benchmark", "cnpg-system", "envoy-gateway-system",
    "external-dns", "external-secrets", "keda", "kube-node-lease", "kube-public", "kube-system", "kyverno",
    "local-path-storage", "login", "monitoring", "nvidia-device-plugin", "openbao", "opencost", "percona-mysql-system",
    "platform-system", "rabbitmq-system", "reloader", "sign-in", "tetragon", "velero",
  ]
}

variable "data_namespaces" {
  description = "The namespaces the cluster's data services run in, which projects workloads and custom may never deploy into either: the environment's, and each environment's sharing the cluster."
  type        = list(string)
  default     = ["data"]
}

variable "app_namespaces" {
  description = "The cluster's app namespaces, its environment's and each guest's (<client>-<env>): the only ones project workloads deploys into, and project custom besides its own custom-*."
  type        = list(string)
  validation {
    condition     = length(var.app_namespaces) > 0
    error_message = "Project workloads deploys into the cluster's app namespaces alone; give at least one."
  }
}

variable "preview_namespaces" {
  description = "The namespaces of the environment's previews, each <client>-<env>-pr-*, a pattern: the only ones project previews deploys into and makes, none where the environment takes no previews."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for pattern in var.preview_namespaces : can(regex("^[a-z0-9-]+-pr-\\*$", pattern))])
    error_message = "A previews' namespace pattern is <client>-<env>-pr-*."
  }
}

variable "namespaced_kinds" {
  description = "The admitted kinds, by API group and kind: the only kinds projects workloads and custom may create, as the planner passes them."
  type = list(object({
    group = string
    kind  = string
  }))
  validation {
    condition     = length(var.namespaced_kinds) > 0
    error_message = "Argo CD reads an empty kind whitelist as every kind; give the admitted kinds."
  }
}

variable "charts" {
  description = "The upstream charts this module installs, each at its pinned version."
  type = map(object({
    repository = string
    chart      = string
    version    = string
    digest     = optional(string)
  }))
  default = {
    argo-cd = { repository = "oci://ghcr.io/argoproj/argo-helm", chart = "argo-cd", version = "10.20.13", digest = "sha256:d5aacf6d0a8ee5a2f80dca2eac9d1a184bc92c41aaeb1e9916b50e3efa911ee5" }
  }
}

variable "images" {
  description = "The images this module sets in place of a chart's default, each pinned by digest."
  type        = map(string)
  default = {
    redis = "docker.io/library/redis:8.12.2-alpine@sha256:7c001f908c1ff6b7cb87fabf75dce17abea4de0f4a4a1e26d94a43a7c2a4ddb2"
  }
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories, where nothing can reach them."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this module's local charts are at delivery/argocd/<chart> below it."
  type        = string
  nullable    = false
}
