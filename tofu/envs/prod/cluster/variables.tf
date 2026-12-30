# generated — edit in custom/, not here
# Every input this root takes. Secrets come from the environment as TF_VAR_<name>, never from a file here; the rest
# are set in terraform.tfvars, which is yours.

variable "zone" {
  description = "The DNS zone the cluster's Gateway serves, its records kept by the zone's DNS provider."
  type        = string
}

variable "admin_cidrs" {
  description = "The addresses that may reach the Kubernetes API's public endpoint: the client's operators and its CI runners. An empty list lets any address reach it, held by its credentials alone."
  type        = list(string)
}

variable "admins" {
  description = "The IAM roles or users, by ARN, granted cluster admin through EKS access entries, beside whoever first applies this root."
  type        = list(string)
  default     = []
}

variable "deletion_protection" {
  description = "Whether EKS refuses to delete the cluster: on, until the environment is removed, when a plan sets it false before the destroy (docs/SETUP.md)."
  type        = bool
  default     = true
}

variable "budget_emails" {
  description = "Who the account's monthly budget tells, by email, when spending reaches 80 % or 100 % of it, or AWS forecasts the month past it."
  type        = list(string)
}
