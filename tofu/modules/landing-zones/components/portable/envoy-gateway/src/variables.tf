variable "zone" {
  description = "The DNS zone whose names Gateway platform serves on its HTTPS listener (*.<zone>)."
  type        = string
}

variable "tls_secret" {
  description = "The Secret in platform-system holding the zone's wildcard certificate, which the certs capability issues."
  type        = string
  default     = "platform-tls"
}

variable "hosts" {
  description = "Every domain the environment's workloads serve; each the zone's wildcard certificate does not cover gets a listener of its own on Gateway platform, with the certificate the certs capability issues for it."
  type        = list(string)
  default     = []
  nullable    = false
}

variable "failover_zone" {
  description = "In prod's standby, prod's DNS zone, whose names Gateway platform also serves with the certificate the certs capability issues for it into <tls_secret>-failover; null elsewhere."
  type        = string
  default     = null
}

variable "service_annotations" {
  description = "Annotations for the Service in front of the proxies, such as a cloud load balancer's location: the zone's facts.load_balancer."
  type        = map(string)
  default     = {}
}

variable "source_ranges" {
  description = "The addresses the load balancer admits, and the proxies trust X-Forwarded-For from, where an edge fronts the Gateway: its ranges and the zone's own. Empty admits everyone and trusts no header."
  type        = list(string)
  default     = []
}

variable "cluster_ip" {
  description = "The address the Service in front of the proxies takes, which the zone's names resolve to inside the cluster behind an edge: the zone's facts.gateway_address. Null lets the cluster choose."
  type        = string
  default     = null
}

variable "charts" {
  description = "The upstream charts this component installs, each at its pinned version."
  type = map(object({
    repository = string
    chart      = string
    version    = string
    digest     = optional(string)
  }))
  default = {
    envoy-gateway = { repository = "oci://docker.io/envoyproxy", chart = "gateway-helm", version = "v1.10.1", digest = "sha256:5f9c690878489c3560d841a73a9d1228ed6616bbb4e40844aee9a853e0fdee9a" }
  }
}

variable "images" {
  description = "The images this component runs, each pinned by digest: the controller, and the proxy EnvoyProxy platform runs Gateway platform's Envoy at."
  type        = map(string)
  default = {
    envoy-gateway = "docker.io/envoyproxy/gateway:v1.10.1@sha256:2a44052a88f02ae07e693543b19f88a8b800e6487433b9ec63d3eefff05cf9fd"
    envoy         = "docker.io/envoyproxy/envoy:distroless-v1.40.2@sha256:09ca6f2140a61ad8df11779a4a30d52b48433d444466328494f9188c9c35eded"
  }
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories; null fetches each chart."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this module's local charts are at landing-zones/components/portable/envoy-gateway/<chart> below it, and the platform-gateway helper's beside them."
  type        = string
  nullable    = false
}
