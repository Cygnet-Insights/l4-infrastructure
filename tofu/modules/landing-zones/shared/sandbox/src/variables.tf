variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this helper's chart is at landing-zones/shared/sandbox/runtime-class below it."
  type        = string
  nullable    = false
}

variable "handler" {
  description = "The handler the sandbox nodes' container runtime runs a pod's virtual machine with: kata on Talos and on AKS's Pod Sandboxing."
  type        = string
  nullable    = false
  validation {
    condition     = length(var.handler) > 0
    error_message = "A sandbox names its handler."
  }
}

variable "node_selector" {
  description = "The labels of the nodes the zone keeps for the sandbox, which carry the taint platform/sandbox."
  type        = map(string)
  nullable    = false
  validation {
    condition     = length(var.node_selector) > 0
    error_message = "A sandbox names the nodes it runs on."
  }
}

variable "overhead" {
  description = "What each sandboxed pod's virtual machine costs its node beyond its containers, which the scheduler counts."
  type        = map(string)
  default     = {}
  nullable    = false
}
