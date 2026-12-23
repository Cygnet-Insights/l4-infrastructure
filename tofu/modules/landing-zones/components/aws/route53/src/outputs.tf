output "provider" {
  description = "The zone's DNS provider, the platform output dns.provider."
  value       = module.external_dns.provider
}

output "dns01" {
  description = "The DNS-01 solver the certs implementation proves the zone's names with: Route53's hosted zone, which cert-manager reaches with its own Pod Identity credentials, so it reads no Secret."
  value       = { route53 = { region = var.region, hostedZoneID = data.aws_route53_zone.this.zone_id } }
  depends_on  = [aws_iam_role_policy.this, aws_eks_pod_identity_association.this]
}

output "failover" {
  description = "What prod's standby reads of this zone to serve prod's names: the zone and its hosted zone's id."
  value       = { zone = var.zone, zone_id = data.aws_route53_zone.this.zone_id }
}

output "failover_dns01" {
  description = "In prod's standby, the DNS-01 solver for prod's zone, where the certificate for prod's names is proven: its Route53 hosted zone, which cert-manager's role may change; null elsewhere."
  value       = local.prod == null ? null : { route53 = { region = var.region, hostedZoneID = local.prod } }
  depends_on  = [aws_iam_role_policy.this, aws_eks_pod_identity_association.this]
}

output "credentials" {
  description = "The credentials the solver reads: none, since cert-manager signs in through Pod Identity."
  value       = {}
  sensitive   = true
}
