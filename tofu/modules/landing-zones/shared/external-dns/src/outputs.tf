output "provider" {
  description = "The zone's DNS provider, the platform output dns.provider."
  value       = var.provider_name
  depends_on  = [helm_release.external_dns]
}
