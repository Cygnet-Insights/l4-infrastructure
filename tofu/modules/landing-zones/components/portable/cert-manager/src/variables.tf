variable "zone" {
  description = "The DNS zone whose wildcard certificate Gateway platform serves (*.<zone>)."
  type        = string
}

variable "external_account" {
  description = "The external account binding an ACME CA asks for before it registers an account, as ZeroSSL and Google Trust Services do: its key's ID and its HMAC key, base64url; null for a CA that asks none, as Let's Encrypt."
  type = object({
    key_id = string
    hmac   = string
  })
  default   = null
  sensitive = true
}

variable "acme" {
  description = "The ACME CA: its directory URL, Let's Encrypt's by default, the account's contact address, and the CA bundle its API's certificate chains to when no public root does, as with a private ACME server."
  type = object({
    server    = optional(string, "https://acme-v02.api.letsencrypt.org/directory")
    email     = string
    ca_bundle = optional(string)
  })
}

variable "dns01" {
  description = "cert-manager's DNS-01 solver for the zone's DNS provider, as its dns01 field reads (cloudflare, rfc2136, ...); it reads its credentials from Secret platform-dns-credentials in cert-manager's namespace."
  type        = any
}

variable "credentials" {
  description = "The DNS provider's credentials, the keys of Secret platform-dns-credentials the solver refers to."
  type        = map(string)
  sensitive   = true
  default     = {}
}

variable "recursive_nameservers" {
  description = "The nameservers alone cert-manager checks a challenge's propagation against (host:port): the zone's facts.resolvers where its cluster DNS answers the zone's names itself (aws-eks), or the zone's own server where it is delegated nowhere; empty, or null, uses the cluster's resolver."
  type        = list(string)
  default     = []
  nullable    = false
}

variable "failover" {
  description = "In prod's standby, prod's zone and the DNS-01 solver that proves names there (the DNS component's failover_dns01): the issuer proves a certificate for prod's names with it, into Secret <gateway.secret>-failover beside the zone's own, each solver kept to its own zone; null elsewhere."
  type = object({
    zone  = string
    dns01 = any
  })
  default = null
}

variable "hosts" {
  description = "Every domain the environment's workloads serve; each the zone's wildcard certificate does not cover gets a certificate of its own, into <gateway.secret>-<the first ten hex digits of the domain's SHA-256>, for the listener Gateway platform gives it."
  type        = list(string)
  default     = []
  nullable    = false
}

variable "gateway" {
  description = "Where Gateway platform reads its certificate: the namespace and Secret the gateway component expects."
  type = object({
    namespace = string
    secret    = string
  })
  default = { namespace = "platform-system", secret = "platform-tls" }
}

variable "extra_cas" {
  description = "Further CA certificates (PEM) every workload in the zone trusts beside the public roots and the internal CA, in the zone trust bundle; null for none."
  type        = string
  default     = null
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories, where nothing can reach them."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this module's local charts are at landing-zones/components/portable/cert-manager/<chart> below it."
  type        = string
  nullable    = false
}
