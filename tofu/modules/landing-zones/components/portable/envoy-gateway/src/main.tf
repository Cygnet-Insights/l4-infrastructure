locals {
  chart = {
    for name, pin in var.charts : name => (
      var.chart_archives != null
      ? { repository = null, chart = "${var.chart_archives}/${pin.chart}-${pin.version}.tgz", version = null }
      : pin.digest != null
      ? { repository = null, chart = "${pin.repository}/${pin.chart}@${pin.digest}", version = null }
      : { repository = pin.repository, chart = pin.chart, version = pin.version }
    )
  }
  crds_chart  = "${var.chart_home}/landing-zones/components/portable/envoy-gateway/crds"
  class_chart = "${var.chart_home}/landing-zones/components/portable/envoy-gateway/class"
  edge_chart  = "${var.chart_home}/landing-zones/components/portable/envoy-gateway/edge"
}

# Envoy Gateway's own CRDs alone, as their chart renders them, vendored into a subchart, since Helm keeps a release's
# chart but never its subcharts in the 1 MiB release Secret: the zone installs the Gateway API's standard channel
# before any ingress.
resource "helm_release" "crds" {
  name             = "envoy-gateway-crds"
  namespace        = "envoy-gateway-system"
  create_namespace = true
  chart            = local.crds_chart
  values           = [yamlencode({ checksum = sha256(join("", [for file in sort(fileset(local.crds_chart, "**")) : filesha256("${local.crds_chart}/${file}")])) })]

  lifecycle {
    precondition {
      condition     = fileexists("${local.crds_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.crds_chart}."
    }
  }
}

# The controller, its image pinned by digest, two replicas, none of the chart's CRDs.
resource "helm_release" "controller" {
  name       = "envoy-gateway"
  namespace  = "envoy-gateway-system"
  repository = local.chart["envoy-gateway"].repository
  chart      = local.chart["envoy-gateway"].chart
  version    = local.chart["envoy-gateway"].version
  values = [yamlencode({
    crds       = { enabled = false }
    global     = { images = { envoyGateway = { image = var.images["envoy-gateway"] } } }
    deployment = { replicas = 2 }
  })]
  timeout    = 600
  depends_on = [helm_release.crds]
}

# GatewayClass envoy-gateway and the EnvoyProxy its Gateways run as: two proxies at the pinned Envoy behind a
# LoadBalancer Service that takes the zone's annotations, which Envoy Gateway reads from here, never from the Gateway;
# behind an edge, the load balancer admits its ranges alone and the Service takes the address the zone pins.
resource "helm_release" "class" {
  name      = "envoy-gateway-class"
  namespace = "envoy-gateway-system"
  chart     = local.class_chart
  values = [yamlencode({
    class              = "envoy-gateway"
    proxyImage         = var.images.envoy
    serviceAnnotations = var.service_annotations
    sourceRanges       = var.source_ranges
    clusterIP          = var.cluster_ip
    checksum           = sha256(join("", [for file in sort(fileset(local.class_chart, "**")) : filesha256("${local.class_chart}/${file}")]))
  })]
  depends_on = [helm_release.controller]

  lifecycle {
    precondition {
      condition     = fileexists("${local.class_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.class_chart}."
    }
  }
}

# Gateway platform on Envoy Gateway's controller, with no sentinel: a controller that cannot read the API exits and
# starts again, and watches routes from its start.
module "platform_gateway" {
  source        = "../../../../shared/platform-gateway/src"
  chart_home    = var.chart_home
  zone          = var.zone
  class         = "envoy-gateway"
  tls_secret    = local.tls_secret
  failover_zone = var.failover_zone
  hosts         = var.hosts
  depends_on    = [helm_release.class]
}

# Behind an edge, the client's address the proxies trust: X-Forwarded-For's, from the edge's ranges alone.
resource "helm_release" "edge" {
  count     = length(var.source_ranges) > 0 ? 1 : 0
  name      = "envoy-gateway-edge"
  namespace = "platform-system"
  chart     = local.edge_chart
  values = [yamlencode({
    trustedRanges = var.source_ranges
    checksum      = sha256(join("", [for file in sort(fileset(local.edge_chart, "**")) : filesha256("${local.edge_chart}/${file}")]))
  })]
  depends_on = [module.platform_gateway]

  lifecycle {
    precondition {
      condition     = fileexists("${local.edge_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.edge_chart}."
    }
  }
}

locals {
  # The Secret in platform-system holding the zone's wildcard certificate, which the certs capability issues.
  tls_secret = "platform-tls"
}
