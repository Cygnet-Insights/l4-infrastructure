output "services" {
  description = "The platform services lib-app assumes of every zone, once installed: the resource metrics API, this helper's metrics-server, which verifies the kubelets it scrapes, or the zone's own, KEDA and Reloader."
  value       = { metrics_api = "metrics.k8s.io", keda = "keda", reloader = "reloader" }
  depends_on  = [helm_release.metrics_server, helm_release.keda, helm_release.reloader]
}
