locals {
  chart = "${var.chart_home}/landing-zones/shared/gateway-api/gateway-api"
}

resource "helm_release" "gateway_api" {
  name      = "gateway-api"
  namespace = "kube-system"
  chart     = local.chart
  values    = [yamlencode({ checksum = sha256(join("", [for file in sort(fileset(local.chart, "**")) : filesha256("${local.chart}/${file}")])) })]

  lifecycle {
    precondition {
      condition     = fileexists("${local.chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.chart}."
    }
  }
}
