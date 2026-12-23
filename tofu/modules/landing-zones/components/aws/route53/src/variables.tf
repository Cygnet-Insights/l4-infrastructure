variable "zone" {
  description = "The DNS zone the Gateway serves, a Route53 public hosted zone the client already holds, delegated from its parent."
  type        = string
}

variable "cluster_name" {
  description = "The EKS cluster, which owns its DNS records in the zone by TXT and names the roles this module makes: the zone's cluster.name."
  type        = string
}

variable "region" {
  description = "The region the AWS SDK signs Route53's calls in, the cluster's: the zone's facts.region."
  type        = string
}

variable "failover" {
  description = "Where the spec keeps a warm standby of prod, this environment's part in moving prod's names: whether it serves them now; in the standby, prod's zone and its hosted zone's id, of this account (the failover output of prod's own call), where cert-manager proves the certificate for prod's names and, while serving, external-dns publishes them; in prod, its names, which external-dns leaves alone while the standby serves them. null without a standby."
  type = object({
    serving = bool
    zone    = optional(string)
    zone_id = optional(string)
    names   = optional(list(string), [])
  })
  default = null
  validation {
    condition     = var.failover == null || (try(var.failover.zone, null) == null) == (try(var.failover.zone_id, null) == null)
    error_message = "prod's zone comes with its hosted zone's id, as prod's call gives them."
  }
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories; null fetches each chart."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: the external-dns helper's chart is below it."
  type        = string
  nullable    = false
}

variable "records" {
  description = "The records the zone publishes beside the ones its routes make, prod's alone: each its name relative to the zone (@ for the zone itself), its type (TXT, MX or CNAME), its values (a TXT record's strings, each whole however long; an MX record's <preference> <host>; a CNAME's one host) and its ttl in seconds."
  type = list(object({
    name   = string
    type   = string
    values = list(string)
    ttl    = number
  }))
  default = []
  validation {
    condition     = alltrue([for record in var.records : contains(["TXT", "MX", "CNAME"], record.type)])
    error_message = "A record is TXT, MX or CNAME."
  }
  validation {
    condition     = length(distinct([for record in var.records : "${record.name}/${record.type}"])) == length(var.records)
    error_message = "A name holds one record of each type; give it every value there."
  }
}
