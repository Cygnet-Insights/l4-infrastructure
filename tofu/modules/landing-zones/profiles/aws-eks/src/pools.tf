# The spec's node pools beside the workers: a managed node group each, fixed at its count, labelled
# platform/pool with its name and tainted the same, so only the workloads naming it land there. A pool with an
# accelerator runs its GPU instance type on AL2023's NVIDIA image, whose driver and container toolkit the image
# carries; the accelerator's device plugin, which the root calls beside the zone, advertises its GPUs. Each takes a
# name after its prefix, so another instance type makes the new group before the old one goes, as the workers' does.
resource "aws_eks_node_group" "pools" {
  for_each               = { for pool in var.nodes.pools : pool.name => pool }
  cluster_name           = aws_eks_cluster.this.name
  node_group_name_prefix = "${each.key}-"
  node_role_arn          = aws_iam_role.nodes.arn
  subnet_ids             = aws_subnet.private[*].id
  version                = var.versions.eks
  ami_type               = each.value.accelerator == null ? "AL2023_x86_64_STANDARD" : "AL2023_x86_64_NVIDIA"
  instance_types         = [each.value.accelerator == null ? var.instance_types[var.size] : var.accelerators[each.value.accelerator].instance_type]
  labels                 = merge({ "platform/pool" = each.key }, each.value.accelerator == null ? {} : { "platform/accelerator" = each.value.accelerator })

  taint {
    key    = "platform/pool"
    value  = each.key
    effect = "NO_SCHEDULE"
  }

  scaling_config {
    desired_size = each.value.count
    min_size     = each.value.count
    max_size     = each.value.count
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
