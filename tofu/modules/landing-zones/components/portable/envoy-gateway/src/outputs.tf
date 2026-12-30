output "gateway_class" {
  description = "The GatewayClass behind Gateway platform, the platform output gateway_class."
  value       = module.platform_gateway.class
}

output "namespace" {
  description = "The namespace Gateway platform lives in, where the certs capability puts its certificate."
  value       = module.platform_gateway.namespace
}
