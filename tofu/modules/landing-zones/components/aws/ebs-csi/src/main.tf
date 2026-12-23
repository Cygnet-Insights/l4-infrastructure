data "aws_partition" "this" {}

data "aws_iam_policy_document" "pod_identity" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

locals {
  chart = "${var.chart_home}/landing-zones/components/aws/ebs-csi/classes"
}

# The driver's controller acts with AWS's own policy for it, which manages only the volumes and snapshots it tags as
# the cluster's (ebs.csi.aws.com/cluster), through a Pod Identity association its add-on makes, so it holds no key.
resource "aws_iam_role" "driver" {
  name               = "${var.cluster_name}-ebs-csi"
  assume_role_policy = data.aws_iam_policy_document.pod_identity.json
}

resource "aws_iam_role_policy_attachment" "driver" {
  role       = aws_iam_role.driver.name
  policy_arn = "arn:${data.aws_partition.this.partition}:iam::aws:policy/AmazonEBSCSIDriverPolicyV2"
}

resource "aws_eks_addon" "driver" {
  cluster_name                = var.cluster_name
  addon_name                  = "aws-ebs-csi-driver"
  addon_version               = "v${var.versions["eks-ebs-csi-driver"]}"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  pod_identity_association {
    role_arn        = aws_iam_role.driver.arn
    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [aws_iam_role_policy_attachment.driver]
}

# The rwx class's file system: EFS, encrypted, its throughput elastic, so it costs nothing until a claim writes to it;
# a mount target in each private subnet, one per availability zone, reached on NFS from the cluster's security group
# alone. Each claim is an access point of its own, which the EFS CSI driver makes, and which forces its own owner on
# every file, so a pod of any user writes.
resource "aws_efs_file_system" "rwx" {
  encrypted       = true
  throughput_mode = "elastic"
  tags            = { Name = "${var.cluster_name}-rwx" }
}

resource "aws_security_group" "rwx" {
  name        = "${var.cluster_name}-efs"
  description = "EFS for the rwx class, reached from the cluster alone"
  vpc_id      = var.network.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "rwx" {
  security_group_id            = aws_security_group.rwx.id
  description                  = "NFS, from pods in the cluster"
  referenced_security_group_id = var.network.security_group
  ip_protocol                  = "tcp"
  from_port                    = 2049
  to_port                      = 2049
}

resource "aws_efs_mount_target" "rwx" {
  count           = length(var.network.private_subnets)
  file_system_id  = aws_efs_file_system.rwx.id
  subnet_id       = var.network.private_subnets[count.index]
  security_groups = [aws_security_group.rwx.id]
}

# The EFS CSI driver's controller acts with AWS's own policy for it, which makes and deletes the access points, through
# a Pod Identity association its add-on makes, so it holds no key.
resource "aws_iam_role" "rwx" {
  name               = "${var.cluster_name}-efs-csi"
  assume_role_policy = data.aws_iam_policy_document.pod_identity.json
}

resource "aws_iam_role_policy_attachment" "rwx" {
  role       = aws_iam_role.rwx.name
  policy_arn = "arn:${data.aws_partition.this.partition}:iam::aws:policy/service-role/AmazonEFSCSIDriverPolicy"
}

resource "aws_eks_addon" "rwx" {
  cluster_name                = var.cluster_name
  addon_name                  = "aws-efs-csi-driver"
  addon_version               = "v${var.versions["eks-efs-csi-driver"]}"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  pod_identity_association {
    role_arn        = aws_iam_role.rwx.arn
    service_account = "efs-csi-controller-sa"
  }

  depends_on = [aws_iam_role_policy_attachment.rwx, aws_efs_mount_target.rwx]
}

# The canonical classes on gp3, encrypted, bound where the pod lands: standard, the cluster's default, at gp3's
# baseline, and fast with IOPS and throughput provisioned above it; and rwx, on the EFS file system above.
resource "helm_release" "classes" {
  name      = "platform-storage"
  namespace = "kube-system"
  chart     = local.chart
  values = [yamlencode({
    rwx      = { fileSystemId = aws_efs_file_system.rwx.id }
    checksum = sha256(join("", [for file in sort(fileset(local.chart, "**")) : filesha256("${local.chart}/${file}")]))
  })]
  depends_on = [aws_eks_addon.driver, aws_eks_addon.rwx]

  lifecycle {
    precondition {
      condition     = fileexists("${local.chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.chart}."
    }
  }
}
