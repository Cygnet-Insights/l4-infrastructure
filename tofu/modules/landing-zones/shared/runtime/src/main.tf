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
}

# The resource metrics API lib-app's HPAs read, where the zone serves none of its own, its image set by digest at the
# release that carries the security fixes its chart's own image lacks.
resource "helm_release" "metrics_server" {
  count      = var.metrics_server ? 1 : 0
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = local.chart["metrics-server"].repository
  chart      = local.chart["metrics-server"].chart
  version    = local.chart["metrics-server"].version
  values     = [yamlencode({ image = regex("^(?P<repository>[^@]+):(?P<tag>[^:@]+@sha256:[0-9a-f]{64})$", var.images["metrics-server"]) })]
}

resource "helm_release" "keda" {
  name             = "keda"
  namespace        = "keda"
  create_namespace = true
  repository       = local.chart.keda.repository
  chart            = local.chart.keda.chart
  version          = local.chart.keda.version
  values = [yamlencode({
    permissions = { operator = { restrict = { secret = false } }, metricServer = { restrict = { secret = false } } }
    volumes = {
      keda = {
        extraVolumes      = [{ name = "platform-trust", configMap = { name = "platform-trust" } }]
        extraVolumeMounts = [{ name = "platform-trust", mountPath = "/custom/ca", readOnly = true }]
      }
    }
  })]
  timeout = 600
}

# With canaries, Reloader restarts a Rollout's pods as it does a Deployment's; the rights on Rollouts come with the
# rollouts service, whose CRD this release is installed before.
resource "helm_release" "reloader" {
  name             = "reloader"
  namespace        = "reloader"
  create_namespace = true
  repository       = local.chart.reloader.repository
  chart            = local.chart.reloader.chart
  version          = local.chart.reloader.version
  values = [yamlencode({
    reloader = merge(
      { reloadStrategy = "annotations", watchGlobally = true },
      var.argo_rollouts ? { isArgoRollouts = true } : {}
    )
  })]
}
