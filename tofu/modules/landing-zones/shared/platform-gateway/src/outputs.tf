output "namespace" {
  description = "The namespace Gateway platform lives in, made here, where the certs capability puts its certificate."
  value       = "platform-system"
  depends_on  = [helm_release.gateway]
}

output "class" {
  description = "The GatewayClass Gateway platform has, the implementation's."
  value       = yamldecode(helm_release.gateway.values[0]).class
}

output "controller" {
  description = "The Deployment the sentinel restarts when the controller stops accepting new routes; null where none runs."
  value       = yamldecode(helm_release.gateway.values[0]).controller
}
