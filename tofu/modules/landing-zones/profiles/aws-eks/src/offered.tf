# What AWS offers where the cluster runs, read at every plan, so a refusal comes before anything is made: the
# cluster's Kubernetes version still in standard support, which its upgrade policy asks for, and each instance type
# the workers and pools run offered in every zone they span. Nothing else reads these.
locals {
  node_types = sort(distinct(concat(
    [var.instance_types[var.size]],
    [for pool in var.nodes.pools : pool.accelerator == null ? var.instance_types[var.size] : var.accelerators[pool.accelerator].instance_type],
  )))
  node_placements = sort([for pair in setproduct(local.node_types, local.zones) : "${pair[0]} in ${pair[1]}"])
}

# tflint-ignore: terraform_unused_declarations
data "aws_eks_cluster_versions" "offered" {
  include_all = true
  lifecycle {
    postcondition {
      condition     = contains([for version in self.cluster_versions : version.cluster_version if version.version_status == "STANDARD_SUPPORT"], var.versions.eks)
      error_message = "EKS no longer offers Kubernetes ${var.versions.eks} in standard support in ${var.region} (${join(", ", [for version in self.cluster_versions : version.version_status if version.cluster_version == var.versions.eks])}): move to a release of this repository's platform that runs a newer version."
    }
  }
}

# tflint-ignore: terraform_unused_declarations
data "aws_ec2_instance_type_offerings" "offered" {
  location_type = "availability-zone"
  filter {
    name   = "instance-type"
    values = local.node_types
  }
  filter {
    name   = "location"
    values = local.zones
  }
  lifecycle {
    postcondition {
      condition     = length(setsubtract(local.node_placements, [for index, type in self.instance_types : "${type} in ${self.locations[index]}"])) == 0
      error_message = "AWS does not offer ${join(", ", sort(setsubtract(local.node_placements, [for index, type in self.instance_types : "${type} in ${self.locations[index]}"])))} in ${var.region}: choose another region, or a pool's accelerator its zones all offer."
    }
  }
}
