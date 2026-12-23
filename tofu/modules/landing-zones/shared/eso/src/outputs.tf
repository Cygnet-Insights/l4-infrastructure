output "store" {
  description = "The canonical ClusterSecretStore every ExternalSecret names."
  value       = "platform"
  depends_on  = [helm_release.store]
}

output "publisher_stores" {
  description = "Each publisher's store, by namespace/ServiceAccount, once it exists: what a data service's PushSecrets name."
  value       = { for name, publisher in var.publishers : "${publisher.namespace}/${publisher.service_account}" => name }
  depends_on  = [helm_release.store]
}

output "publisher_deletion" {
  description = "Each publisher's deletion policy, by namespace/ServiceAccount: what a data service's PushSecrets do with a pushed secret as they go, Delete where they made it, None where the identity implementation made it and destroys it, since a publisher may not delete a secret it didn't make and its finalizer would wait forever."
  value       = { for publisher in var.publishers : "${publisher.namespace}/${publisher.service_account}" => publisher.deletion }
}
