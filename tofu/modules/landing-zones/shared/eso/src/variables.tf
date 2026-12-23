variable "provider_spec" {
  description = "ClusterSecretStore platform's provider, as ESO's spec.provider reads, which the secretStore component gives for itself; it signs in as ServiceAccount platform-store in external-secrets."
  type        = any
}

variable "publishers" {
  description = "The stores data services publish through, by name: each usable from its namespace alone, with the provider the identity implementation gives it, signing in as its ServiceAccount, and its PushSecrets' deletion policy, Delete where they make each secret, None where the identity implementation makes and destroys it."
  type = map(object({
    namespace       = string
    service_account = string
    deletion        = string
    provider        = any
  }))
  default = {}

  validation {
    condition     = alltrue([for publisher in values(var.publishers) : contains(["Delete", "None"], publisher.deletion)])
    error_message = "A publisher's deletion is Delete or None, External Secrets' two deletion policies."
  }
}

variable "offsite" {
  description = "The zone's offsite store, which the backup service writes to and the bridge publishes, published at its {client}/{env}/offsite path in the objectstore shape: the endpoint, whose certificate chains to the zone trust bundle, the bucket and the region; null publishes none."
  type = object({
    path     = string
    endpoint = string
    bucket   = string
    region   = string
  })
  default = null
  validation {
    condition     = var.offsite == null || can(regex("^[a-z0-9-]+/[a-z0-9-]+/offsite$", var.offsite.path)) && startswith(try(var.offsite.endpoint, ""), "https://")
    error_message = "The offsite store is published at {client}/{env}/offsite and its endpoint is https."
  }
}

variable "offsite_credentials" {
  description = "The offsite store's access key."
  type = object({
    access_key = string
    secret_key = string
  })
  sensitive = true
  default   = null
}

variable "sign_in" {
  description = "The sign-ins the zone's broker signs people in for, published for their proxies: each environment's {client}/{env}/sign-in path, the broker's issuer, and its workloads, each with its client's id at the broker, whose secret sign_in_secrets holds; empty publishes none."
  type = list(object({
    path      = string
    issuer    = string
    workloads = list(object({ name = string, client = string }))
  }))
  default  = []
  nullable = false
  validation {
    condition     = alltrue([for site in var.sign_in : can(regex("^[a-z0-9-]+/[a-z0-9-]+/sign-in$", site.path)) && startswith(site.issuer, "https://")])
    error_message = "A sign-in is published at {client}/{env}/sign-in, and its issuer is https."
  }
}

variable "sign_in_secrets" {
  description = "Each sign-in client's secret at the broker, by its id."
  type        = map(string)
  sensitive   = true
  default     = {}
  nullable    = false
}

variable "charts" {
  description = "The upstream charts this helper installs, each at its pinned version."
  type = map(object({
    repository = string
    chart      = string
    version    = string
    digest     = optional(string)
  }))
  default = {
    external-secrets = { repository = "oci://ghcr.io/external-secrets/charts", chart = "external-secrets", version = "2.15.0", digest = "sha256:839666a0c7dd395b4c6bdc616e31b3a839407afbedf33620696578ab6f2268cb" }
  }
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories; null fetches each chart."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this module's local charts are at landing-zones/shared/eso/<chart> below it."
  type        = string
  nullable    = false
}
