# The CIS Kubernetes benchmark, weekly: a CronJob per run in namespace cis-benchmark, each starting kube-bench on a
# node of its kind, reading the node's processes and the host paths its zone names, and printing its results as JSON,
# which the cluster's log collector keeps. A run fails when a check the zone does not skip fails, so the CronJob's last
# success says the benchmark last passed; the platform's monitoring reads that.
locals {
  chart = "${var.chart_home}/landing-zones/shared/benchmark/kube-bench"
}

resource "helm_release" "benchmark" {
  name      = "cis-benchmark"
  namespace = "kube-system"
  chart     = local.chart
  values = [yamlencode({
    image     = var.image
    schedule  = local.schedule
    benchmark = var.benchmark.name
    runs      = var.benchmark.runs
    checksum  = sha256(join("", [for file in sort(fileset(local.chart, "**")) : filesha256("${local.chart}/${file}")]))
  })]

  lifecycle {
    precondition {
      condition     = fileexists("${local.chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.chart}."
    }
  }
}

locals {
  # When the benchmark runs each week, as a cron schedule in UTC.
  schedule = "17 4 * * 0"
}
