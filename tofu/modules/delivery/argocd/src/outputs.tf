output "namespace" {
  description = "Argo CD's namespace, where every Application and project lives."
  value       = "argocd"
  depends_on  = [helm_release.argocd]
}

output "projects" {
  description = "The projects Applications run in: root, platform, workloads and custom."
  value       = ["custom", "platform", "root", "workloads"]
  depends_on  = [helm_release.bootstrap]
}

output "root" {
  description = "Whether the root Application exists yet; false until the platform components' checks have passed on the bare zone."
  value       = var.root != null
  depends_on  = [helm_release.bootstrap]
}
