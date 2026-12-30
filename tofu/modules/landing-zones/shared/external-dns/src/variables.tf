variable "zone" {
  description = "The DNS zone external-dns publishes the HTTPRoutes' names into, and no other."
  type        = string
}

variable "zones" {
  description = "Further zones external-dns publishes the HTTPRoutes' names into: prod's, in a standby that serves prod's names."
  type        = list(string)
  default     = []
}

variable "excluded" {
  description = "Names external-dns neither makes nor deletes records for, with every name below them: prod's own, in prod while its standby serves them."
  type        = list(string)
  default     = []
}

variable "provider_name" {
  description = "external-dns's provider for the zone, such as cloudflare, or rfc2136 for a BIND server."
  type        = string
}

variable "args" {
  description = "The provider's own arguments, such as an RFC 2136 server's address."
  type        = list(string)
  default     = []
}

variable "env" {
  description = "Environment variables external-dns reads its credentials from, each naming a key of credentials (CF_API_TOKEN = api-token)."
  type        = map(string)
  default     = {}
}

variable "settings" {
  description = "Environment variables external-dns reads that hold no secret, such as the AWS SDK's region where its credentials come from Pod Identity, which names none."
  type        = map(string)
  default     = {}
}

variable "files" {
  description = "Files external-dns reads that hold no secret, by name, mounted read-only in /etc/kubernetes from ConfigMap external-dns-files: Azure's azure.json, which no flag replaces."
  type        = map(string)
  default     = {}
}

variable "credentials" {
  description = "The DNS provider's credentials, the keys of Secret external-dns-credentials."
  type        = map(string)
  sensitive   = true
  default     = {}
}

variable "owner" {
  description = "The TXT owner id that marks this cluster's records, so two clusters sharing a zone never touch each other's."
  type        = string
}

variable "images" {
  description = "The images this component runs, each pinned by digest: external-dns itself, past the chart's own where a security release needs it."
  type        = map(string)
  default = {
    external-dns = "registry.k8s.io/external-dns/external-dns:v0.24.0@sha256:a80a146d2540fa138565e404f0625157271071a06093021f27ae19d8316d10f9"
  }
}

variable "charts" {
  description = "The upstream charts this component installs, each at its pinned version, by its OCI digest where upstream publishes one."
  type = map(object({
    repository = string
    chart      = string
    version    = string
    digest     = optional(string)
  }))
  default = {
    external-dns = { repository = "oci://registry.k8s.io/external-dns/charts", chart = "external-dns", version = "1.24.0", digest = "sha256:1273036048cd516dfd077a27b653c15c28aba69b676ec3b081e00be90abec8a5" }
  }
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories; null fetches each chart."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this module's local charts are at landing-zones/shared/external-dns/<chart> below it."
  type        = string
  nullable    = false
}
