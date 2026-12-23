# yours to edit — written once, never changed by an upgrade
# Your own infrastructure in this environment (docs/CUSTOMIZING.md, OpenTofu): the platform root calls this module, so its
# resources share that root's state and plan, and it reads what the platform gives from var.platform. Name each value
# you read in its type, as object({ secret_store = any, dns = object({ zone = string }) }): an upgrade's checks then
# fail at tofu validate, before anything applies, should a new version stop giving one. An upgrade never changes
# this directory.
terraform {
  required_version = ">= 1.12"
}

# tflint-ignore: terraform_unused_declarations
variable "platform" {
  description = "What the platform gives (the platform root's outputs.tf): the values this module reads."
  type        = object({})
  sensitive   = true
}
