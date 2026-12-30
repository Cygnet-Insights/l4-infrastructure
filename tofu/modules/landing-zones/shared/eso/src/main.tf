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
  store_chart   = "${var.chart_home}/landing-zones/shared/eso/store"
  offsite_chart = "${var.chart_home}/landing-zones/shared/eso/offsite"
  sign_in_chart = "${var.chart_home}/landing-zones/shared/eso/sign-in"
  signed_in = merge([
    for place, site in var.sign_in : { for index, workload in site.workloads : "s${place}w${index}" => workload }
  ]...)
}

# Each sign-in's cookie secret, which its proxy signs its session cookies with.
resource "random_password" "cookie" {
  for_each = local.signed_in
  length   = 32
  special  = false
}

# The sign-ins the zone's broker signs people in for, published at each environment's {client}/{env}/sign-in path
# through the platform's own publisher: the issuer, and each workload's client id, client secret and cookie secret,
# the secrets as sensitive settings, never in values.
resource "helm_release" "sign_in" {
  count     = length(var.sign_in) == 0 ? 0 : 1
  name      = "sign-in"
  namespace = "platform-system"
  chart     = local.sign_in_chart
  values = [yamlencode({
    publisherStore = "publish-platform-system-sign-in"
    sites          = var.sign_in
    checksum       = sha256(join("", [for file in sort(fileset(local.sign_in_chart, "**")) : filesha256("${local.sign_in_chart}/${file}")]))
  })]
  set_sensitive = flatten([for key in sort(keys(local.signed_in)) : [
    { name = "secrets.${key}.clientSecret", value = var.sign_in_secrets[local.signed_in[key].client] },
    { name = "secrets.${key}.cookieSecret", value = random_password.cookie[key].result },
  ]])
  depends_on = [helm_release.store]

  lifecycle {
    precondition {
      condition     = fileexists("${local.sign_in_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.sign_in_chart}."
    }
  }
}

resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  namespace        = "external-secrets"
  create_namespace = true
  repository       = local.chart["external-secrets"].repository
  chart            = local.chart["external-secrets"].chart
  version          = local.chart["external-secrets"].version
  values           = [yamlencode({ installCRDs = true })]
  timeout          = 600
}

resource "helm_release" "store" {
  name      = "platform-store"
  namespace = "external-secrets"
  chart     = local.store_chart
  values = [yamlencode({
    provider   = var.provider_spec
    publishers = [for name in sort(keys(var.publishers)) : { name = name, namespace = var.publishers[name].namespace, provider = var.publishers[name].provider }]
    checksum   = sha256(join("", [for file in sort(fileset(local.store_chart, "**")) : filesha256("${local.store_chart}/${file}")]))
  })]
  depends_on = [helm_release.external_secrets]

  lifecycle {
    precondition {
      condition     = fileexists("${local.store_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.store_chart}."
    }
  }
}

# The zone's off-site store the backup service writes to, published at its {client}/{env}/offsite path in the
# objectstore shape through the platform's own publisher; the credentials travel as sensitive settings, never in
# values. It lives in platform-system, which the ingress implementation's Gateway makes first.
resource "helm_release" "offsite" {
  count     = var.offsite == null ? 0 : 1
  name      = "offsite"
  namespace = "platform-system"
  chart     = local.offsite_chart
  values = [yamlencode({
    path           = var.offsite.path
    endpoint       = var.offsite.endpoint
    bucket         = var.offsite.bucket
    region         = var.offsite.region
    publisherStore = "publish-platform-system-offsite"
    checksum       = sha256(join("", [for file in sort(fileset(local.offsite_chart, "**")) : filesha256("${local.offsite_chart}/${file}")]))
  })]
  set_sensitive = [
    { name = "credentials.accessKey", value = var.offsite_credentials.access_key },
    { name = "credentials.secretKey", value = var.offsite_credentials.secret_key },
  ]
  depends_on = [helm_release.store]

  lifecycle {
    precondition {
      condition     = fileexists("${local.offsite_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.offsite_chart}."
    }
  }
}
