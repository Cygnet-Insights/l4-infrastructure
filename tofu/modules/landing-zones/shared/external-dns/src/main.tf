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
  credentials_chart = "${var.chart_home}/landing-zones/shared/external-dns/credentials"
  mounts            = length(var.files) == 0 ? [] : ["files"]

  # external-dns publishes every HTTPRoute hostname in the zone, and only there, owning its records by TXT: sync, so a
  # deleted route's record goes too. A standby serving prod's names publishes them in prod's zone too, and prod, while
  # it doesn't serve them, leaves them alone, neither making nor deleting them.
  image = regex("^(?P<repository>[^@]+):(?P<tag>[^:@]+@sha256:[0-9a-f]{64})$", var.images["external-dns"])
  external_dns = {
    image              = { repository = local.image.repository, tag = local.image.tag }
    provider           = { name = var.provider_name }
    sources            = ["gateway-httproute"]
    policy             = "sync"
    registry           = "txt"
    txtOwnerId         = var.owner
    domainFilters      = concat([var.zone], var.zones)
    excludeDomains     = var.excluded
    interval           = "1m"
    triggerLoopOnEvent = true
    extraArgs          = var.args
    extraVolumes       = [for name in local.mounts : { name = name, configMap = { name = "external-dns-files" } }]
    extraVolumeMounts  = [for name in local.mounts : { name = name, mountPath = "/etc/kubernetes", readOnly = true }]
    env = concat(
      [for name in sort(keys(var.env)) : { name = name, valueFrom = { secretKeyRef = { name = "external-dns-credentials", key = var.env[name] } } }],
      [for name in sort(keys(var.settings)) : { name = name, value = var.settings[name] }],
    )
  }
}

resource "helm_release" "credentials" {
  name             = "external-dns-credentials"
  namespace        = "external-dns"
  create_namespace = true
  chart            = local.credentials_chart
  values = [yamlencode({
    files    = var.files
    checksum = sha256(join("", [for file in sort(fileset(local.credentials_chart, "**")) : filesha256("${local.credentials_chart}/${file}")]))
  })]
  set_sensitive = [for key in sort(keys(nonsensitive(var.credentials))) : { name = "credentials.${key}", value = var.credentials[key] }]

  lifecycle {
    precondition {
      condition     = fileexists("${local.credentials_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.credentials_chart}."
    }
  }
}

resource "helm_release" "external_dns" {
  name       = "external-dns"
  namespace  = "external-dns"
  repository = local.chart["external-dns"].repository
  chart      = local.chart["external-dns"].chart
  version    = local.chart["external-dns"].version
  values     = [yamlencode(local.external_dns)]
  depends_on = [helm_release.credentials]
}
