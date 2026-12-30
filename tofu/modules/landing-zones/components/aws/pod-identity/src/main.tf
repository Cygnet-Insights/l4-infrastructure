data "aws_partition" "this" {}

data "aws_caller_identity" "this" {}

locals {
  arn     = "arn:${data.aws_partition.this.partition}"
  secrets = "${local.arn}:secretsmanager:${var.region}:${data.aws_caller_identity.this.account_id}:secret:${var.store_provider.aws.prefix}"

  # Each publisher's role, named for its namespace and ServiceAccount by a short hash, since IAM's 64 characters
  # hold the cluster's name and little else: the ESO controller's role assumes <cluster>-pub-* alone.
  publishers = { for publisher in var.publishers : "${publisher.namespace}/${publisher.service_account}" => publisher }
  workloads  = { for workload in var.workloads : "${workload.namespace}/${workload.service_account}" => workload }
  sentinel   = "${var.store_provider.aws.prefix}conformance/platform/probe"
}

data "aws_iam_policy_document" "controller" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "AWS"
      identifiers = [var.controller_role]
    }
  }
}

data "aws_iam_policy_document" "publisher" {
  for_each = local.publishers
  statement {
    actions = [
      "secretsmanager:CreateSecret", "secretsmanager:PutSecretValue", "secretsmanager:UpdateSecret", "secretsmanager:TagResource",
      "secretsmanager:DescribeSecret", "secretsmanager:GetSecretValue", "secretsmanager:DeleteSecret",
      "secretsmanager:DeleteResourcePolicy",
    ]
    resources = [for path in sort(each.value.paths) : "${local.secrets}${path}-??????"]
  }
}

# A publisher writes exactly its own secret paths: the bridge's store for it, usable from its namespace alone, assumes
# this role from the ESO controller's, and its PushSecrets create, update, tag and delete those secrets and no
# other. Updating a secret it pushed, ESO first deletes any resource policy on it, so a publisher without
# DeleteResourcePolicy publishes once and never again: a rotated password never reached the store (2026-11-06).
resource "aws_iam_role" "publisher" {
  for_each           = local.publishers
  name               = "${var.cluster_name}-pub-${substr(sha256(each.key), 0, 12)}"
  description        = "${var.cluster_name}: publishes ${each.key}'s credentials"
  assume_role_policy = data.aws_iam_policy_document.controller.json
  tags               = { namespace = each.value.namespace, service-account = each.value.service_account }
}

resource "aws_iam_role_policy" "publisher" {
  for_each = local.publishers
  name     = "publish"
  role     = aws_iam_role.publisher[each.key].name
  policy   = data.aws_iam_policy_document.publisher[each.key].json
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

data "aws_iam_policy_document" "probe" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["${local.secrets}conformance/platform/probe-??????"]
  }
}

# The identity probe: ServiceAccount probe in conformance-identity takes a role that reads the sentinel the store
# seeds, and nothing else, through its own association, the way any workload's ServiceAccount would.
resource "aws_iam_role" "probe" {
  name               = "${var.cluster_name}-probe"
  assume_role_policy = data.aws_iam_policy_document.pod_identity.json
}

resource "aws_iam_role_policy" "probe" {
  name   = "sentinel"
  role   = aws_iam_role.probe.name
  policy = data.aws_iam_policy_document.probe.json
}

resource "aws_eks_pod_identity_association" "probe" {
  cluster_name    = var.cluster_name
  namespace       = "conformance-identity"
  service_account = "probe"
  role_arn        = aws_iam_role.probe.arn
}

# Each workload with an identity of its own: a role trusting EKS Pod Identity alone, named like a publisher's by a
# short hash, which holds no policy until the client grants one in custom/tofu, and its association, so the
# workload's ServiceAccount stays unannotated and its pods take the role's credentials from the node's agent.
resource "aws_iam_role" "workload" {
  for_each           = local.workloads
  name               = "${var.cluster_name}-wl-${substr(sha256(each.key), 0, 12)}"
  description        = "${var.cluster_name}: ${each.key}'s own identity"
  assume_role_policy = data.aws_iam_policy_document.pod_identity.json
  tags               = { namespace = each.value.namespace, service-account = each.value.service_account }
}

resource "aws_eks_pod_identity_association" "workload" {
  for_each        = local.workloads
  cluster_name    = var.cluster_name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = aws_iam_role.workload[each.key].arn
}
