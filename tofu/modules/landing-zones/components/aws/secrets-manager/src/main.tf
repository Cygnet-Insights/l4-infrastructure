data "aws_partition" "this" {}

data "aws_caller_identity" "this" {}

locals {
  arn    = "arn:${data.aws_partition.this.partition}"
  prefix = "${var.cluster_name}/"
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

# The ESO controller's role, through the Pod Identity association of the bridge's ServiceAccount: it reads the
# cluster's secrets and nothing else, so ClusterSecretStore platform serves every ExternalSecret under the prefix, and
# it assumes the publishers' roles, which the identity implementation makes, each writing its own paths alone.
data "aws_iam_policy_document" "controller" {
  statement {
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
    resources = ["${local.arn}:secretsmanager:${var.region}:${data.aws_caller_identity.this.account_id}:secret:${local.prefix}*"]
  }
  statement {
    actions   = ["sts:AssumeRole", "sts:TagSession"]
    resources = ["${local.arn}:iam::${data.aws_caller_identity.this.account_id}:role/${var.cluster_name}-pub-*"]
  }
}

resource "aws_iam_role" "controller" {
  name               = "${var.cluster_name}-external-secrets"
  assume_role_policy = data.aws_iam_policy_document.pod_identity.json
}

resource "aws_iam_role_policy" "controller" {
  name   = "secrets"
  role   = aws_iam_role.controller.name
  policy = data.aws_iam_policy_document.controller.json
}

resource "aws_eks_pod_identity_association" "controller" {
  cluster_name    = var.cluster_name
  namespace       = "external-secrets"
  service_account = "external-secrets"
  role_arn        = aws_iam_role.controller.arn
}

# The sentinel the conformance checks read, through ClusterSecretStore platform and with the identity probe's own
# role; it goes at once when the cluster does, holding nothing secret.
resource "aws_secretsmanager_secret" "sentinel" {
  name                    = "${local.prefix}conformance/platform/probe"
  description             = "${var.cluster_name}: the conformance checks' sentinel"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "sentinel" {
  secret_id     = aws_secretsmanager_secret.sentinel.id
  secret_string = jsonencode({ sentinel = "sentinel-ok" })
}
