output "name" {
  description = "The benchmark kube-bench holds the zone to, as kube-bench names it."
  value       = var.benchmark.name
}

output "cronjobs" {
  description = "The CronJobs in namespace cis-benchmark, one for each run, which a run on demand starts a Job from."
  value       = [for run in var.benchmark.runs : "kube-bench-${run.name}"]
  depends_on  = [helm_release.benchmark]
}
