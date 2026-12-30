variable "charts" {
  description = "The upstream charts this helper installs, each at its pinned version, by its OCI digest where upstream publishes one."
  type = map(object({
    repository = string
    chart      = string
    version    = string
    digest     = optional(string)
  }))
  default = {
    metrics-server = { repository = "https://kubernetes-sigs.github.io/metrics-server", chart = "metrics-server", version = "3.14.0" }
    keda           = { repository = "https://kedacore.github.io/charts", chart = "keda", version = "2.21.2" }
    reloader       = { repository = "oci://ghcr.io/stakater/charts", chart = "reloader", version = "2.2.21", digest = "sha256:d8daf25bbedcc180fa4bb35297709f9539c0e231f1d7815080541810deadaa98" }
  }
}

variable "metrics_server" {
  description = "Whether to install metrics-server: false where the zone serves the resource metrics API itself (GKE and AKS run their own in kube-system, whose ServiceAccount a release of the same name cannot adopt)."
  type        = bool
  default     = true
}

variable "argo_rollouts" {
  description = "Whether a workload rolls out as a canary, so Reloader restarts Argo Rollouts' Rollouts too."
  type        = bool
  default     = false
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories, where nothing can reach them."
  type        = string
  default     = null
}

variable "images" {
  description = "The images set past their charts' own, each pinned by digest: metrics-server's, at the release that carries the security fixes its chart's lags behind."
  type        = map(string)
  default = {
    metrics-server = "registry.k8s.io/metrics-server/metrics-server:v0.9.2@sha256:4d9d1c00911c693b5c17f5306c76955822a9c4b822ae6e8d37ff6829b5eadbd1"
  }
}
