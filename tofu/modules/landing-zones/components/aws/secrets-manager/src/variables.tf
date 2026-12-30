variable "cluster_name" {
  description = "The EKS cluster whose secrets live under its own prefix, <cluster>/, so two clusters in one account never read each other's: the zone's cluster.name."
  type        = string
}

variable "region" {
  description = "The region the secrets live in, the cluster's: the zone's facts.region."
  type        = string
}
