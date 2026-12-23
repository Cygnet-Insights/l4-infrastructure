variable "charts" {
  description = "The upstream charts this helper installs, each at its pinned version."
  type = map(object({
    repository = string
    chart      = string
    version    = string
  }))
  default = {
    metrics-server = { repository = "https://kubernetes-sigs.github.io/metrics-server", chart = "metrics-server", version = "3.14.0" }
    keda           = { repository = "https://kedacore.github.io/charts", chart = "keda", version = "2.21.2" }
    reloader       = { repository = "https://stakater.github.io/stakater-charts", chart = "reloader", version = "2.2.21" }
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
