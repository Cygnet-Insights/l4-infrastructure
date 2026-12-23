data "aws_partition" "this" {}

data "aws_route53_zone" "this" {
  name         = var.zone
  private_zone = false
}

# In prod's standby, prod's hosted zone, by the id prod's call gives: cert-manager proves the certificate for prod's
# names there, and external-dns publishes them there while the standby serves them.
locals {
  arn     = "arn:${data.aws_partition.this.partition}"
  prod    = try(var.failover.zone_id, null)
  serving = try(var.failover.serving, true)
  zones   = [for id in distinct(compact([data.aws_route53_zone.this.zone_id, local.prod])) : "${local.arn}:route53:::hostedzone/${id}"]
  args    = concat(["--aws-zone-type=public"], [for id in distinct(compact([data.aws_route53_zone.this.zone_id, local.serving ? local.prod : null])) : "--zone-id-filter=${id}"])
  # The further zone external-dns publishes in, prod's while a standby serves it, and the names it leaves alone, prod's
  # own while it doesn't.
  published = local.serving && local.prod != null ? [var.failover.zone] : []
  excluded  = local.serving ? [] : var.failover.names
  # external-dns publishes the zone's records and cert-manager its DNS-01 proofs, each through a Pod Identity
  # association of its own ServiceAccount, so neither holds a key.
  roles = {
    external-dns = { namespace = "external-dns", service_account = "external-dns", policy = data.aws_iam_policy_document.external_dns.json }
    cert-manager = { namespace = "cert-manager", service_account = "cert-manager", policy = data.aws_iam_policy_document.cert_manager.json }
  }
}

data "aws_iam_policy_document" "pod_identity" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "external_dns" {
  statement {
    actions   = ["route53:ChangeResourceRecordSets", "route53:ListResourceRecordSets", "route53:ListTagsForResources"]
    resources = local.zones
  }
  statement {
    actions   = ["route53:ListHostedZones"]
    resources = ["*"]
  }
}

data "aws_iam_policy_document" "cert_manager" {
  statement {
    actions   = ["route53:ChangeResourceRecordSets", "route53:ListResourceRecordSets"]
    resources = local.zones
  }
  statement {
    actions   = ["route53:GetChange"]
    resources = ["${local.arn}:route53:::change/*"]
  }
  statement {
    actions   = ["route53:ListHostedZonesByName"]
    resources = ["*"]
  }
}

resource "aws_iam_role" "this" {
  for_each           = local.roles
  name               = "${var.cluster_name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity.json
}

resource "aws_iam_role_policy" "this" {
  for_each = local.roles
  name     = "route53"
  role     = aws_iam_role.this[each.key].name
  policy   = each.value.policy
}

resource "aws_eks_pod_identity_association" "this" {
  for_each        = local.roles
  cluster_name    = var.cluster_name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = aws_iam_role.this[each.key].arn
}

# Route53 through the external-dns helper: the zone's records alone, by the hosted zone's ID, signed with the
# ServiceAccount's Pod Identity credentials in the cluster's region; prod's zone too in a standby serving prod's names,
# and in prod, while its standby serves them, every record but those names'.
module "external_dns" {
  source         = "../../../../shared/external-dns/src"
  chart_home     = var.chart_home
  chart_archives = var.chart_archives
  zone           = var.zone
  provider_name  = "aws"
  args           = local.args
  zones          = local.published
  excluded       = local.excluded
  settings       = { AWS_REGION = var.region }
  owner          = var.cluster_name
  depends_on     = [aws_iam_role_policy.this, aws_eks_pod_identity_association.this]
}
