# generated — edit in custom/, not here
# What the platform gives everything that runs on it: the cluster's API, how a workload proves who it is, the secret
# store, the storage classes, the gateway, DNS and certificates. The platform checks read them from
# tofu output -json, and your own module under custom/ takes them as var.platform.
output "cluster_endpoint" {
  description = "The Kubernetes API."
  value       = local.platform.cluster_endpoint
}

output "cluster_ca_ref" {
  description = "Where the API's CA is read from."
  value       = local.platform.cluster_ca_ref
}

output "identity" {
  description = "How a workload proves who it is to the secret store and the cloud."
  value       = local.platform.identity
}

output "secret_store" {
  description = "The store behind ClusterSecretStore platform."
  value       = local.platform.secret_store
}

output "storage_classes" {
  description = "The storage classes every workload asks for: standard, fast and, where the zone has one, rwx."
  value       = local.platform.storage_classes
}

output "gateway_class" {
  description = "The GatewayClass behind Gateway platform."
  value       = local.platform.gateway_class
}

output "dns" {
  description = "The zone, its DNS provider and how certificates are proven."
  value       = local.platform.dns
}

output "oidc_issuer" {
  description = "The issuer the API server trusts for people's access."
  value       = local.platform.oidc_issuer
}

output "_internal" {
  description = "The zone's own outputs: the parameters of the platform checks, the cluster's CA and, on Talos, the talosconfig."
  sensitive   = true
  value       = local.platform._internal
}
