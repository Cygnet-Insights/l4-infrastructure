output "runtime_class" {
  description = "The RuntimeClass a privileged workload's pod names, the canonical sandbox."
  value       = "sandbox"
  depends_on  = [helm_release.runtime_class]
}
