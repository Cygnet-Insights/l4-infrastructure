output "solver" {
  description = "How the zone's certificates are proven, the platform output dns.solver."
  value       = "acme-dns01"
  depends_on  = [helm_release.issuer]
}

output "issuer" {
  description = "The ClusterIssuer every other platform certificate may use."
  value       = "platform"
  depends_on  = [helm_release.issuer]
}

output "internal_issuer" {
  description = "The ClusterIssuer of in-cluster service certificates, which chain to the zone trust bundle."
  value       = module.cert_manager.internal_issuer
}

output "trust_bundle" {
  description = "The ConfigMap in every namespace, key ca.crt, holding every CA a workload trusts."
  value       = module.cert_manager.trust_bundle
}
