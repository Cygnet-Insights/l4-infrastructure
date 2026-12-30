data "aws_partition" "this" {}

locals {
  arn = "arn:${data.aws_partition.this.partition}"
}

data "aws_iam_policy_document" "eks" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["eks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "nodes" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "cluster" {
  name               = "${var.cluster_name}-cluster"
  assume_role_policy = data.aws_iam_policy_document.eks.json
}

resource "aws_iam_role_policy_attachment" "cluster" {
  role       = aws_iam_role.cluster.name
  policy_arn = "${local.arn}:iam::aws:policy/AmazonEKSClusterPolicy"
}

# A privileged workload's sandbox, where a spec runs one: EKS Auto Mode beside the managed workers, whose
# general-purpose pool makes the nodes Nitro Sandboxes run on, which needs its compute, load balancing and block
# storage on together, and these policies on the control plane's role.
resource "aws_iam_role_policy_attachment" "auto_mode" {
  for_each   = toset(var.sandbox ? ["AmazonEKSComputePolicy", "AmazonEKSBlockStoragePolicy", "AmazonEKSLoadBalancingPolicy", "AmazonEKSNetworkingPolicy"] : [])
  role       = aws_iam_role.cluster.name
  policy_arn = "${local.arn}:iam::aws:policy/${each.value}"
}

resource "aws_iam_role" "auto_mode" {
  count              = var.sandbox ? 1 : 0
  name               = "${var.cluster_name}-auto-nodes"
  assume_role_policy = data.aws_iam_policy_document.nodes.json
}

resource "aws_iam_role_policy_attachment" "auto_mode_nodes" {
  for_each   = toset(var.sandbox ? ["AmazonEKSWorkerNodeMinimalPolicy", "AmazonEC2ContainerRegistryPullOnly"] : [])
  role       = aws_iam_role.auto_mode[0].name
  policy_arn = "${local.arn}:iam::aws:policy/${each.value}"
}

# The key Kubernetes Secrets are envelope-encrypted with at rest, the client's own, rotated yearly, which the control
# plane uses through its role alone.
resource "aws_kms_key" "secrets" {
  description         = "${var.cluster_name}: Kubernetes Secrets at rest"
  enable_key_rotation = true
}

data "aws_iam_policy_document" "secrets" {
  statement {
    actions   = ["kms:Encrypt", "kms:Decrypt", "kms:DescribeKey", "kms:ListGrants", "kms:CreateGrant"]
    resources = [aws_kms_key.secrets.arn]
  }
}

resource "aws_iam_role_policy" "secrets" {
  name   = "secrets-key"
  role   = aws_iam_role.cluster.name
  policy = data.aws_iam_policy_document.secrets.json
}

# The control plane's log group, made before the cluster so EKS writes into it rather than making one of its own,
# which keeps every log forever and outlives a destroy; it goes after the cluster, so nothing writes to it once gone.
resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = var.log_retention_days
}

# The control plane AWS runs, at the pinned Kubernetes version and on standard support alone, so it never drifts
# into extended support's bill: its API answers admin_cidrs publicly (any address with none) and the nodes
# privately, it signs in principals by access entry alone (no aws-auth ConfigMap), and it logs the API, the audit
# trail and sign-ins. Nothing beneath it is self-managed: AWS's add-ons below are the zone's CNI, kube-proxy, Pod
# Identity agent and DNS.
resource "aws_eks_cluster" "this" {
  name                          = var.cluster_name
  version                       = var.versions.eks
  role_arn                      = aws_iam_role.cluster.arn
  bootstrap_self_managed_addons = false
  deletion_protection           = var.deletion_protection
  enabled_cluster_log_types     = ["api", "audit", "authenticator"]

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true
  }

  vpc_config {
    subnet_ids              = aws_subnet.private[*].id
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = length(var.admin_cidrs) == 0 ? ["0.0.0.0/0"] : var.admin_cidrs
  }

  encryption_config {
    resources = ["secrets"]
    provider {
      key_arn = aws_kms_key.secrets.arn
    }
  }

  upgrade_policy {
    support_type = "STANDARD"
  }

  dynamic "compute_config" {
    for_each = aws_iam_role.auto_mode
    content {
      enabled       = true
      node_pools    = ["general-purpose"]
      node_role_arn = compute_config.value.arn
    }
  }

  dynamic "kubernetes_network_config" {
    for_each = aws_iam_role.auto_mode
    content {
      elastic_load_balancing {
        enabled = true
      }
    }
  }

  dynamic "storage_config" {
    for_each = aws_iam_role.auto_mode
    content {
      block_storage {
        enabled = true
      }
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.cluster,
    aws_iam_role_policy_attachment.auto_mode,
    aws_iam_role_policy.secrets,
    aws_cloudwatch_log_group.cluster,
  ]
}

resource "aws_eks_access_entry" "admin" {
  for_each      = toset(var.admins)
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value
}

resource "aws_eks_access_policy_association" "admin" {
  for_each      = toset(var.admins)
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_eks_access_entry.admin[each.value].principal_arn
  policy_arn    = "${local.arn}:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  access_scope {
    type = "cluster"
  }
}

# The add-ons a node needs before it turns Ready: the VPC CNI, whose network-policy agent enforces every
# NetworkPolicy, kube-proxy, and the Pod Identity agent, which hands each associated ServiceAccount its role.
resource "aws_eks_addon" "vpc_cni" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "vpc-cni"
  addon_version               = "v${var.versions["eks-vpc-cni"]}"
  configuration_values        = jsonencode({ enableNetworkPolicy = "true" })
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "kube-proxy"
  addon_version               = "v${var.versions["eks-kube-proxy"]}"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "pod_identity_agent" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "eks-pod-identity-agent"
  addon_version               = "v${var.versions["eks-pod-identity-agent"]}"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
}

# The workers' role: joining the cluster, pulling from AWS's registries, and the VPC CNI's own address management,
# which its node agent runs with on the host network. No pod reaches it: the instance metadata service answers one
# hop alone, so a pod gets AWS credentials only through a Pod Identity association.
resource "aws_iam_role" "nodes" {
  name               = "${var.cluster_name}-nodes"
  assume_role_policy = data.aws_iam_policy_document.nodes.json
}

resource "aws_iam_role_policy_attachment" "nodes" {
  for_each   = toset(["AmazonEKSWorkerNodePolicy", "AmazonEC2ContainerRegistryPullOnly", "AmazonEKS_CNI_Policy"])
  role       = aws_iam_role.nodes.name
  policy_arn = "${local.arn}:iam::aws:policy/${each.value}"
}

resource "aws_launch_template" "nodes" {
  name = "${var.cluster_name}-nodes"

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size = 50
      volume_type = "gp3"
      encrypted   = true
    }
  }
}

# The workers: a managed node group on AL2023 in the private subnets, fixed at the spec's count, replaced one node at
# a time when its version or image moves.
# The workers' group takes a name of its own after its prefix, so a change AWS can't make in place, another instance
# type, makes the new group before the old one drains and goes, never leaving the cluster without nodes.
resource "aws_eks_node_group" "workers" {
  cluster_name           = aws_eks_cluster.this.name
  node_group_name_prefix = "workers-"
  node_role_arn          = aws_iam_role.nodes.arn
  subnet_ids             = aws_subnet.private[*].id
  version                = var.versions.eks
  ami_type               = "AL2023_x86_64_STANDARD"
  instance_types         = [var.instance_types[var.size]]

  scaling_config {
    desired_size = var.nodes.workers
    min_size     = var.nodes.workers
    max_size     = var.nodes.workers
  }

  update_config {
    max_unavailable = 1
  }

  launch_template {
    id      = aws_launch_template.nodes.id
    version = aws_launch_template.nodes.latest_version
  }

  depends_on = [aws_iam_role_policy_attachment.nodes, aws_eks_addon.vpc_cni, aws_eks_addon.kube_proxy, aws_eks_addon.pod_identity_agent]

  lifecycle {
    create_before_destroy = true
  }
}

# CoreDNS once there are nodes to run it on: two replicas, and its Corefile answering every name under the zone, and
# the zone's apex by name, which the pattern's one label or more never matches, with the Service in front of the
# ingress's proxies, since the Gateway's address is a load balancer outside the cluster
# that a client's NetworkPolicy could open only as 443 to anywhere, and each of the cluster's own domains outside the
# zone too, so an app reaches its own domain inside the cluster; the zone's own records outside it stay the world's,
# which the certs implementation asks past this rewrite (facts.resolvers).
resource "aws_eks_addon" "coredns" {
  cluster_name  = aws_eks_cluster.this.name
  addon_name    = "coredns"
  addon_version = "v${var.versions["eks-coredns"]}"
  configuration_values = jsonencode({
    replicaCount = 2
    corefile = templatefile("${path.module}/config/Corefile.tftpl", {
      zone    = replace(var.zone, ".", "\\.")
      gateway = var.gateway
      hosts   = sort([for host in distinct(var.hosts) : host if !endswith(host, ".${var.zone}")])
    })
  })
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  depends_on                  = [aws_eks_node_group.workers]
}
