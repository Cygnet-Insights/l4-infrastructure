variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this helper's chart is at landing-zones/shared/gateway-api/gateway-api below it."
  type        = string
  nullable    = false
}
