variable "recursive_nameservers" {
  description = "The nameservers alone cert-manager checks a DNS-01 challenge's propagation against (host:port): the zone's facts.resolvers where its cluster DNS answers the zone's names itself (aws-eks), or the zone's own server where it is delegated nowhere; empty, or null, uses the cluster's resolver."
  type        = list(string)
  default     = []
  nullable    = false
}

variable "solver_checksum" {
  description = "A checksum of the DNS-01 solvers' settings, which cert-manager's pod carries: the pod then starts only once the DNS component has granted the solver its credentials, since EKS gives a pod its Pod Identity credentials as it starts and never after, and starts again when the solver changes. Null where no DNS-01 solver is used."
  type        = string
  default     = null
}

variable "gateway_api" {
  description = "Whether cert-manager proves a certificate over HTTP-01 through Gateway platform, which needs its Gateway API support; off unless a name outside the zone needs one."
  type        = bool
  default     = false
  nullable    = false
}

variable "extra_cas" {
  description = "Further CA certificates (PEM) every workload in the zone trusts beside the public roots and the internal CA, in the zone trust bundle; null for none."
  type        = string
  default     = null
}

variable "images" {
  description = "The images this helper sets, each pinned by digest: the trust chart's wait for trust-manager's webhook, and trust-manager's default CA package, the public roots of Bundle platform-trust."
  type        = map(string)
  default = {
    busybox                 = "docker.io/library/busybox:1.38.0@sha256:850f8d5ddea5167d5818f023fbbf809d9dcffc9d3c844e597e26b27b401ab7d5"
    trust-pkg-debian-trixie = "quay.io/jetstack/trust-pkg-debian-trixie:20250419-deb13u1.1@sha256:477cc69ef6a026b90a6d67d4ac7114735c5f66edf1cc97e68b9da599adf231af"
  }
}

variable "charts" {
  description = "The upstream charts this helper installs, each at its pinned version, by its OCI digest where upstream publishes one."
  type = map(object({
    repository = string
    chart      = string
    version    = string
    digest     = optional(string)
  }))
  default = {
    cert-manager  = { repository = "oci://quay.io/jetstack/charts", chart = "cert-manager", version = "v1.22.0", digest = "sha256:dbc23aaa355e78f3c7e0d4d0fdeb677935bcd5d999b02675d05ee57a7c134016" }
    trust-manager = { repository = "oci://quay.io/jetstack/charts", chart = "trust-manager", version = "v0.26.0", digest = "sha256:946c6e52f0a6e251c81102de83ffc6e0b11446193bed8670d4cdbfd3cecbc2e8" }
  }
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories, where nothing can reach them."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this helper's trust chart is at landing-zones/shared/certs/trust below it."
  type        = string
  nullable    = false
}
