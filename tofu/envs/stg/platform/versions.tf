# generated — edit in custom/, not here
# The engines this root runs on, OpenTofu or Terraform alike, and the providers its modules use, at the versions
# .terraform.lock.hcl locks. The state lives in your own object storage (backend.tf).
terraform {
  required_version = ">= 1.12"
  required_providers {
    aws    = { source = "hashicorp/aws", version = "6.75.0" }
    helm   = { source = "hashicorp/helm", version = "3.3.0" }
    random = { source = "hashicorp/random", version = "3.9.1" }
  }
}
