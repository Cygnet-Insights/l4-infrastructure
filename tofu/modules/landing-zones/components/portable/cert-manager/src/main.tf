locals {
  issuer_chart = "${var.chart_home}/landing-zones/components/portable/cert-manager/issuer"

  # The domains the zone's wildcard certificate does not cover, *.<zone> naming one label alone, each with a certificate
  # of its own for the listener Gateway platform gives it, its Secret keyed by the domain's hash as the listener's is:
  # the zone's own name and a name further below it are proven over DNS-01 as the wildcard is, and a name outside the
  # zone, whose DNS is the client's, over HTTP-01 through Gateway platform's plain-HTTP listener.
  labels = length(split(".", var.zone)) + 1
  hosts = [
    for host in sort(distinct(var.hosts)) : {
      hostname = host
      secret   = "${var.gateway.secret}-${substr(sha256(host), 0, 10)}"
    } if !(endswith(host, ".${var.zone}") && length(split(".", host)) == local.labels)
  ]
  outside = [for host in local.hosts : host.hostname if host.hostname != var.zone && !endswith(host.hostname, ".${var.zone}")]
}

# cert-manager, trust-manager and the zone's trust through the certs helper, every certs implementation's alike. The
# solver's checksum has cert-manager start after the DNS component's grant of its credentials, which dns01 waits for.
module "cert_manager" {
  source                = "../../../../shared/certs/src"
  chart_home            = var.chart_home
  chart_archives        = var.chart_archives
  recursive_nameservers = var.recursive_nameservers
  solver_checksum       = sha256(jsonencode([var.dns01, try(var.failover.dns01, null)]))
  extra_cas             = var.extra_cas
  gateway_api           = length(local.outside) > 0
}

# A root rendered before the helper held these releases itself: kept, never reinstalled.
moved {
  from = helm_release.cert_manager
  to   = module.cert_manager.helm_release.cert_manager
}

moved {
  from = helm_release.trust_manager
  to   = module.cert_manager.helm_release.trust_manager
}

moved {
  from = helm_release.trust
  to   = module.cert_manager.helm_release.trust
}

resource "helm_release" "issuer" {
  name      = "platform-issuer"
  namespace = module.cert_manager.namespace
  chart     = local.issuer_chart
  values = [yamlencode({
    zone     = var.zone
    acme     = { server = var.acme.server, email = var.acme.email, caBundle = var.acme.ca_bundle }
    dns01    = var.dns01
    failover = var.failover
    gateway  = var.gateway
    hosts    = local.hosts
    http01   = length(local.outside) == 0 ? null : { names = local.outside, gateway = { name = "platform", namespace = var.gateway.namespace, sectionName = "http" } }
    checksum = sha256(join("", [for file in sort(fileset(local.issuer_chart, "**")) : filesha256("${local.issuer_chart}/${file}")]))
  })]
  # An ACME CA that registers an account only against an external account binding takes its key's ID and its HMAC,
  # which cert-manager decodes as base64url without padding, so any padding goes.
  set_sensitive = concat(
    [for key in sort(keys(nonsensitive(var.credentials))) : { name = "credentials.${key}", value = var.credentials[key] }],
    var.external_account == null ? [] : [
      { name = "externalAccount.keyID", value = var.external_account.key_id },
      { name = "externalAccount.hmac", value = replace(var.external_account.hmac, "/=+$/", "") },
    ],
  )
  depends_on = [module.cert_manager]

  lifecycle {
    precondition {
      condition     = fileexists("${local.issuer_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.issuer_chart}."
    }
  }
}
