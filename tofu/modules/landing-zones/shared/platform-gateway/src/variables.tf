variable "zone" {
  description = "The DNS zone whose names Gateway platform serves on its HTTPS listener (*.<zone>)."
  type        = string
}

variable "class" {
  description = "The GatewayClass of the ingress implementation's controller, which serves Gateway platform."
  type        = string
}

variable "controller" {
  description = "The Deployment the gateway sentinel restarts when the controller stops accepting new routes, for an ingress whose Gateway API handling can stop after an API server restart and not come back (Cilium's operator); null runs no sentinel."
  type = object({
    namespace  = string
    deployment = string
  })
  default = null
}

variable "tls_secret" {
  description = "The Secret in platform-system holding the zone's wildcard certificate, which the certs capability issues."
  type        = string
  default     = "platform-tls"
}

variable "failover_zone" {
  description = "On a standby of prod, prod's DNS zone, whose names Gateway platform also serves, on listener https-failover with the certificate the certs capability issues for it into <tls_secret>-failover; null elsewhere."
  type        = string
  default     = null
}

variable "hosts" {
  description = "Every domain the environment's workloads serve. Each the zone's wildcard certificate does not cover, the zone's own name, a name two or more labels below it or a name outside it, gets an HTTPS listener of its own, with the certificate the certs capability issues for it into <tls_secret>-<the first ten hex digits of the domain's SHA-256>."
  type        = list(string)
  default     = []
  nullable    = false
}

variable "service_annotations" {
  description = "Annotations for the Service the controller makes for Gateway platform, such as a cloud load balancer's location, or the address a CNI's own pool gives it."
  type        = map(string)
  default     = {}
}

variable "images" {
  description = "The images this helper runs itself, each pinned by digest: curl, which the Gateway's sentinel runs."
  type        = map(string)
  default = {
    curl = "docker.io/curlimages/curl:8.24.0@sha256:7e4453d5b75226300a567e6b7b865d8c0da503d1550bbf5cd57849d69c8d9d4c"
  }
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this helper's local chart is at landing-zones/shared/platform-gateway/gateway below it."
  type        = string
  nullable    = false
}
