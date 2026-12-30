terraform {
  required_version = ">= 1.12"
  required_providers {
    helm   = { source = "hashicorp/helm", version = "3.3.0" }
    random = { source = "hashicorp/random", version = "3.9.1" }
  }
}
