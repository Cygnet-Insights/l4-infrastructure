output "namespace" {
  description = "cert-manager's namespace, where a certs implementation's issuer release goes once cert-manager serves."
  value       = helm_release.cert_manager.namespace
}

output "internal_issuer" {
  description = "The ClusterIssuer of in-cluster service certificates, which chain to the zone trust bundle."
  value       = "platform-internal"
  depends_on  = [helm_release.trust]
}

output "internal_ca" {
  description = "The Secret in cert-manager's namespace holding the zone's internal CA, which a CA issuer signs with."
  value       = "platform-internal-ca"
  depends_on  = [helm_release.trust]
}

output "trust_bundle" {
  description = "The ConfigMap in every namespace, key ca.crt, holding every CA a workload trusts."
  value       = "platform-trust"
  depends_on  = [helm_release.trust]
}
