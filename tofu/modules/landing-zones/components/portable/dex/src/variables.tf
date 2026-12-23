variable "zone" {
  description = "The zone's DNS name: the issuer is https://login.<zone>, served through Gateway platform under the zone's certificate."
  type        = string
}

variable "client_id" {
  description = "The OIDC client the API server's tokens are issued to, its audience; public, since kubectl's login plugin holds no secret."
  type        = string
  default     = "kubernetes"
}

variable "clients" {
  description = "The cluster's own apps that sign people in through the broker, each a confidential client whose secret this module generates and the clients output hands back: its id, its name on the sign-in page, and the addresses it may return people to."
  type = list(object({
    id            = string
    name          = string
    redirect_uris = list(string)
  }))
  default = []
  validation {
    condition     = alltrue([for client in var.clients : can(regex("^[a-z][a-z0-9-]*$", client.id)) && client.id != var.client_id])
    error_message = "A client's id is a lowercase identifier other than the cluster's own client."
  }
}

variable "sign_in_clients" {
  description = "The sign-ins in front of the cluster's workloads, one per workload and environment, each a confidential client as the clients are: its id, its workload's name on the sign-in page, and its domain's callback."
  type = list(object({
    id            = string
    name          = string
    redirect_uris = list(string)
  }))
  default  = []
  nullable = false
  validation {
    condition     = alltrue([for client in var.sign_in_clients : can(regex("^sign-in-[a-z0-9-]+$", client.id))])
    error_message = "A sign-in's client id is sign-in-<workload>-<environment>."
  }
}

variable "accounts" {
  description = "Extra local accounts, each an email with its groups and a password this module generates, kept in Secret login-accounts: for a test rig's checks alone, never for people."
  type = list(object({
    email  = string
    groups = optional(list(string), [])
  }))
  default = []
}

variable "connectors" {
  description = "Dex's upstream identity connectors, as Dex's configuration reads them (a GitHub connector restricted to the client's organization and teams); a credential is written as $NAME and given in connector_secrets."
  type        = any
  default     = []
}

variable "connector_secrets" {
  description = "The connectors' credentials by environment variable name, which Dex reads from Secret login-connectors."
  type        = map(string)
  sensitive   = true
  default     = {}
}

variable "token_lifetime" {
  description = "How long an ID token is valid; a short one keeps a stolen kubeconfig short-lived."
  type        = string
  default     = "1h"
}

variable "images" {
  description = "The images this component runs, each pinned by digest: Dex itself, past the chart's own where a security release needs it."
  type        = map(string)
  default = {
    dex = "ghcr.io/dexidp/dex:v2.46.1@sha256:65b72ca0f4b0bf6d4ada84ec21da8851782563404ac7b8f926923d27ceced9ab"
  }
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
    dex = { repository = "oci://ghcr.io/dexidp/helm-charts", chart = "dex", version = "0.26.0", digest = "sha256:36abf1cd81cb90c2a2d37e46c613fd6179cbad231ec4a283634d421e9e9e0dbd" }
  }
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories; null fetches each chart."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this module's local charts are at landing-zones/components/portable/dex/<chart> below it."
  type        = string
  nullable    = false
}
