output "storage_classes" {
  description = "The canonical StorageClasses this component makes, the platform output storage_classes: standard and fast on EBS, and rwx on EFS, which many nodes mount at once."
  value       = { standard = "standard", fast = "fast", rwx = "rwx" }
  depends_on  = [helm_release.classes]
}
