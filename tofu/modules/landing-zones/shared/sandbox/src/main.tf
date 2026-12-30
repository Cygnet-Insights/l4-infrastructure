locals {
  chart = "${var.chart_home}/landing-zones/shared/sandbox/runtime-class"
}

resource "helm_release" "runtime_class" {
  name      = "sandbox"
  namespace = "kube-system"
  chart     = local.chart
  values = [yamlencode({
    handler      = var.handler
    nodeSelector = var.node_selector
    overhead     = var.overhead
    checksum     = sha256(join("", [for file in sort(fileset(local.chart, "**")) : filesha256("${local.chart}/${file}")]))
  })]

  lifecycle {
    precondition {
      condition     = fileexists("${local.chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.chart}."
    }
  }
}
