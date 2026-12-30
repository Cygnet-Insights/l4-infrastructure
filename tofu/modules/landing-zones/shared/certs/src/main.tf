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
  trust_chart = "${var.chart_home}/landing-zones/shared/certs/trust"

  # Each certificate is an explicit Certificate, so cert-manager's Gateway API support stays off, unless a name outside
  # the zone is proven over HTTP-01 through Gateway platform, which needs it. Without pinned nameservers, or a solver's
  # checksum, or that support, the value is null, which Helm drops. Its startup check, a Job the release waits for, holds
  # the release until the webhook answers with the CA cainjector writes, so trust-manager, which creates cert-manager
  # objects at once, never meets a webhook its API server can't yet trust.
  cert_manager = {
    crds                          = { enabled = true }
    startupapicheck               = { enabled = true }
    podAnnotations                = var.solver_checksum == null ? null : { "checksum/dns01-solver" = var.solver_checksum }
    dns01RecursiveNameservers     = length(var.recursive_nameservers) == 0 ? null : join(",", var.recursive_nameservers)
    dns01RecursiveNameserversOnly = length(var.recursive_nameservers) > 0
    config = var.gateway_api ? {
      apiVersion = "controller.config.cert-manager.io/v1alpha1"
      kind       = "ControllerConfiguration"
      gatewayAPI = { enabled = true }
    } : null
  }
}

resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  namespace        = "cert-manager"
  create_namespace = true
  repository       = local.chart["cert-manager"].repository
  chart            = local.chart["cert-manager"].chart
  version          = local.chart["cert-manager"].version
  values           = [yamlencode(local.cert_manager)]
  timeout          = 600
  wait             = true
}

# trust-manager keeps the zone trust bundle in every namespace; its Bundle reads its sources from cert-manager's
# namespace, and the Debian CA package at its own pin supplies the public roots, by digest. Secret targets stay off:
# they would give it read access to every Secret in the cluster.
locals {
  trust_package = regex("^(?P<repository>[^@]+):(?P<tag>[^:@]+)@(?P<digest>sha256:[0-9a-f]{64})$", var.images["trust-pkg-debian-trixie"])
}

resource "helm_release" "trust_manager" {
  name       = "trust-manager"
  namespace  = "cert-manager"
  repository = local.chart["trust-manager"].repository
  chart      = local.chart["trust-manager"].chart
  version    = local.chart["trust-manager"].version
  values = [yamlencode({
    app                 = { trust = { namespace = "cert-manager" } }
    defaultPackage      = { enabled = true }
    defaultPackageImage = local.trust_package
    secretTargets       = { enabled = false }
  })]
  timeout    = 600
  atomic     = true
  depends_on = [helm_release.cert_manager]
}

resource "helm_release" "trust" {
  name      = "platform-trust"
  namespace = "cert-manager"
  chart     = local.trust_chart
  values = [yamlencode({
    extraCas  = var.extra_cas
    waitImage = var.images["busybox"]
    checksum  = sha256(join("", [for file in sort(fileset(local.trust_chart, "**")) : filesha256("${local.trust_chart}/${file}")]))
  })]
  depends_on = [helm_release.trust_manager]

  lifecycle {
    precondition {
      condition     = fileexists("${local.trust_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.trust_chart}."
    }
  }
}
