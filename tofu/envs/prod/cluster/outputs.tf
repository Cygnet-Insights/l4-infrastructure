# generated — edit in custom/, not here
# What the platform root reads of this one, from this root's state: the landing zone's outputs, each as the zone gives
# it, and the DNS zone, which you set here alone.
output "cluster" {
  description = "The cluster: its name, the API's address, and where its CA is read from."
  value       = module.zone.cluster
}

output "facts" {
  description = "What the platform components may read of the zone: its region, network and load balancers."
  value       = module.zone.facts
}

output "offsite" {
  description = "The off-site store the data services copy their backups to, or null where the zone holds none."
  value       = module.zone.offsite
}

output "kubernetes" {
  description = "How both roots' helm providers reach the cluster."
  sensitive   = true
  value       = module.zone.kubernetes
}

output "internal" {
  description = "The zone's own outputs, which the platform checks read: the cluster's CA and, on Talos, the talosconfig."
  sensitive   = true
  value       = module.zone.internal
}

output "dns_zone" {
  description = "The DNS zone the cluster's Gateway serves, which the platform root's components publish and certify."
  value       = var.zone
}

output "applied" {
  description = "The platform's version this root was last applied at, which the platform root records for the checks."
  value       = "0.1.0"
}
