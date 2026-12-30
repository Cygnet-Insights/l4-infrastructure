output "release" {
  description = "The CRDs' release, for what must wait on them: an ingress controller reads the Gateway API only where its CRDs exist when it starts."
  value       = helm_release.gateway_api.name
}
