variable "cluster_name" {
  description = "The EKS cluster the driver runs in, which its role is named after: the zone's cluster.name."
  type        = string
}

variable "network" {
  description = "The zone's network (facts.network): the VPC, the private subnets EFS takes a mount target in, one per availability zone, and the cluster's security group, which alone reaches them."
  type = object({
    vpc_id          = string
    private_subnets = list(string)
    security_group  = string
  })
}

variable "versions" {
  description = "The EBS and EFS CSI drivers' managed add-on versions, each at its pinned version (without its v)."
  type        = map(string)
  default     = { eks-ebs-csi-driver = "1.69.1-eksbuild.1", eks-efs-csi-driver = "3.6.0-eksbuild.1" }
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: this module's local charts are at landing-zones/components/aws/ebs-csi/<chart> below it."
  type        = string
  nullable    = false
}
