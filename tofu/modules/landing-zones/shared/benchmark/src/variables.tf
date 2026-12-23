variable "benchmark" {
  description = "The CIS Kubernetes benchmark the zone is held to: kube-bench's name for it, and each run: what it checks (kube-bench's targets), the checks the zone answers by its own design, which it skips, whether it runs on a control plane, and the host paths it reads, each mounted read-only."
  type = object({
    name = string
    runs = list(object({
      name          = string
      targets       = list(string)
      skip          = optional(list(string), [])
      control_plane = optional(bool, false)
      mounts        = optional(list(string), [])
    }))
  })
  nullable = false

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]*$", var.benchmark.name)) && length(var.benchmark.runs) > 0
    error_message = "A benchmark is named as kube-bench names it (cis-1.12, eks-1.8.0) and has at least one run."
  }

  validation {
    condition     = alltrue([for run in var.benchmark.runs : length(run.targets) > 0 && alltrue([for target in run.targets : contains(["master", "node", "controlplane", "etcd", "policies", "managedservices"], target)])])
    error_message = "Every run checks one or more of kube-bench's targets: master, node, controlplane, etcd, policies, managedservices."
  }

  validation {
    condition     = alltrue([for run in var.benchmark.runs : can(regex("^[a-z][a-z0-9-]{0,40}$", run.name))]) && length(distinct([for run in var.benchmark.runs : run.name])) == length(var.benchmark.runs)
    error_message = "Each run has a name of its own: lowercase letters, digits and hyphens, starting with a letter."
  }

  validation {
    condition     = alltrue([for run in var.benchmark.runs : alltrue([for check in run.skip : can(regex("^[0-9]+(\\.[0-9]+)*$", check))])])
    error_message = "A skipped check is a check or group number, such as 4.1.1 or 1.1."
  }

  validation {
    condition     = alltrue([for run in var.benchmark.runs : alltrue([for mount in run.mounts : startswith(mount, "/")])])
    error_message = "A run's host paths are absolute."
  }
}

variable "image" {
  description = "kube-bench's image, by digest."
  type        = string
  default     = "docker.io/aquasec/kube-bench:v0.17.0@sha256:6ec44f70a156bc2b622a421c6848b280bfd514fd28ae198d8e78ea1c943984ea"

  validation {
    condition     = can(regex("@sha256:[0-9a-f]{64}$", var.image))
    error_message = "kube-bench's image is pinned by digest."
  }
}

variable "schedule" {
  description = "When the benchmark runs each week, as a cron schedule in UTC."
  type        = string
  default     = "17 4 * * 0"
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this helper's local chart is at landing-zones/shared/benchmark/kube-bench below it."
  type        = string
  nullable    = false
}
