# generated — edit in custom/, not here
# Every input this root takes; what it shares with the cluster root, the DNS zone among them, it reads from that root's
# state. Secrets come from the environment as TF_VAR_<name>, never from a file here; the rest are set in
# terraform.tfvars, which is yours.

variable "offsite_access_key" {
  description = "The access key of the client's offsite bucket, l4-offsite, which the backups write to."
  type        = string
  sensitive   = true
}

variable "offsite_secret_key" {
  description = "The secret key that goes with offsite_access_key."
  type        = string
  sensitive   = true
}

variable "acme_email" {
  description = "The contact on the Let's Encrypt account that issues the zone's certificates."
  type        = string
}

variable "github_organization" {
  description = "The GitHub organization whose members alone sign in through the login broker, its teams their groups; null lets any GitHub account sign in, each admitted only where a role or the operators' list names its email."
  type        = string
  default     = null
}

variable "github_client_id" {
  description = "The client ID of the GitHub OAuth app for the login broker, whose callback is https://login.<zone>/callback."
  type        = string
}

variable "github_client_secret" {
  description = "The client secret of the GitHub OAuth app for the login broker."
  type        = string
  sensitive   = true
}

variable "gitops_root" {
  description = "Argo CD's root Application: branch prod and path gitops/envs/prod/root, set once the platform components' checks have passed on the bare zone; null until then."
  type = object({
    revision = string
    path     = string
  })
  default = null
}

variable "gitops_hold" {
  description = "Whether Argo CD syncs nothing from its root by itself: give TF_VAR_gitops_hold=true to the platform apply of a rebuild, so the environment's data comes back before any app starts, then apply again without it, as the README's section on rebuilding an environment says. On a running environment it pauses syncs and removes nothing."
  type        = bool
  default     = false
}
