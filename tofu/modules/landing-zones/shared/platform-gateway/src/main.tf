locals {
  chart = "${var.chart_home}/landing-zones/shared/platform-gateway/gateway"

  # The domains the wildcard certificate does not cover, *.<zone> naming one label alone: the zone's own name, a name
  # further below it, and a name outside it, whose DNS is the client's. Each gets a listener of its own, its name and
  # its certificate's Secret keyed by the domain's hash, which the certs capability's certificate for it shares.
  labels = length(split(".", var.zone)) + 1
  hosts = [
    for host in sort(distinct(var.hosts)) : {
      hostname  = host
      name      = "https-${substr(sha256(host), 0, 10)}"
      tlsSecret = "${var.tls_secret}-${substr(sha256(host), 0, 10)}"
    } if !(endswith(host, ".${var.zone}") && length(split(".", host)) == local.labels)
  ]
}

resource "helm_release" "gateway" {
  name      = "platform-gateway"
  namespace = "kube-system"
  chart     = local.chart
  values = [yamlencode({
    zone               = var.zone
    class              = var.class
    controller         = var.controller
    tlsSecret          = var.tls_secret
    failover           = var.failover_zone == null ? null : { zone = var.failover_zone, tlsSecret = "${var.tls_secret}-failover" }
    hosts              = local.hosts
    serviceAnnotations = var.service_annotations
    sentinel           = var.controller == null ? null : { image = var.images.curl, schedule = "*/2 * * * *" }
    checksum           = sha256(join("", [for file in sort(fileset(local.chart, "**")) : filesha256("${local.chart}/${file}")]))
  })]

  lifecycle {
    precondition {
      condition     = fileexists("${local.chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.chart}."
    }
    precondition {
      condition     = length(local.hosts) <= 60
      error_message = "Gateway platform takes 64 listeners, and ${length(local.hosts)} domains need one of their own: serve more of them under the zone's wildcard, one label below ${var.zone}."
    }
    precondition {
      condition     = var.failover_zone == null || var.failover_zone != var.zone
      error_message = "This standby's DNS zone is prod's own, ${var.zone}: give it a zone of its own in its cluster root's terraform.tfvars, such as a name under prod's, or its listeners and its tools' names would collide with prod's."
    }
  }
}
