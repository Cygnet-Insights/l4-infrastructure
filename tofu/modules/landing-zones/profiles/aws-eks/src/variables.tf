variable "store_endpoint" {
  description = "Whether an object store's buckets are S3's, which the cluster then reaches through an interface endpoint in the VPC, its addresses inside the zone's network."
  type        = bool
  default     = false
  nullable    = false
}

variable "sandbox" {
  description = "Whether the zone runs a privileged workload's VM sandbox: EKS Auto Mode beside the managed workers, whose nodes run Nitro Sandboxes, and RuntimeClass sandbox on them alone."
  type        = bool
  default     = false
  nullable    = false
}

variable "sandbox_handler" {
  description = "The handler of Nitro Sandboxes' isolated mode, RuntimeClass isolated-sandbox's, which RuntimeClass sandbox repeats: kubectl get runtimeclass isolated-sandbox shows it."
  type        = string
  default     = "isolated-sandbox"
  nullable    = false
}

variable "cluster_name" {
  description = "The cluster's name: EKS, its VPC and each IAM role it makes carry it (<cluster>-<role>), and it owns the zone's DNS records. At most 28 characters, so every role it names stays within IAM's 64."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,27}$", var.cluster_name))
    error_message = "A lowercase name: letters, digits and -, starting with a letter, at most 28 characters."
  }
}

variable "region" {
  description = "The AWS region the cluster and its data live in (landingZone.region)."
  type        = string
  validation {
    condition     = contains(["eu-central-1", "eu-west-1", "us-east-1", "us-west-2"], var.region)
    error_message = "One of eu-central-1, eu-west-1, us-east-1, us-west-2: the regions the capability index offers."
  }
}

variable "size" {
  description = "The environment's size, which picks its workers' instance type and how many NAT gateways it pays for (environments.<env>.size)."
  type        = string
  default     = "standard"
  validation {
    condition     = contains(["standard", "small"], var.size)
    error_message = "standard or small."
  }
}

variable "instance_types" {
  description = "The workers' EC2 instance type by size, x86 to match the node group's AL2023 image."
  type        = map(string)
  default = {
    standard = "m7i.xlarge"
    small    = "t3a.large"
  }
}

variable "nodes" {
  description = "How many control planes and workers (landingZone.nodes): AWS runs the control plane, so none of the cluster's own, and at least two workers, so a drain always has a node to move to; and the spec's node pools, each its name, its count of nodes and the accelerator each node carries, if any."
  type = object({
    control_plane = number
    workers       = number
    pools = optional(list(object({
      name        = string
      count       = number
      accelerator = optional(string)
    })), [])
  })
  validation {
    condition     = alltrue([for pool in var.nodes.pools : pool.accelerator == null || contains(keys(var.accelerators), coalesce(pool.accelerator, "-"))])
    error_message = "A pool's accelerator is one of var.accelerators."
  }
  validation {
    condition     = var.nodes.control_plane == 0 && var.nodes.workers >= 2
    error_message = "No control plane of the cluster's own (AWS runs it) and at least two workers."
  }
}

variable "network_cidr" {
  description = "The VPC, platform.yaml's landingZone.network or this default, a private /16 whose private subnets the nodes and every pod take their addresses from (the VPC CNI): it must not overlap the Service range, 172.20.0.0/16."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.network_cidr, 0)) && endswith(var.network_cidr, "/16")
    error_message = "network_cidr is a /16, which the public and private subnets are carved from."
  }
}

variable "admin_cidrs" {
  description = "The addresses allowed to reach the Kubernetes API's public endpoint (operators, the client's CI); the nodes reach it privately. Empty for none: any address then, AWS IAM alone admitting a request."
  type        = list(string)
}

variable "log_retention_days" {
  description = "How many days CloudWatch keeps the control plane's API, audit and sign-in logs: a year by default, the window an audit reads; one of the periods CloudWatch offers."
  type        = number
  default     = 365
  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be one of the periods CloudWatch offers: 1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288 or 3653."
  }
}

variable "admins" {
  description = "The IAM principals (role or user ARNs) EKS grants cluster admin through access entries, beside whoever creates the cluster."
  type        = list(string)
  default     = []
}

variable "zone" {
  description = "The DNS zone the cluster's Gateway serves: inside the cluster its names resolve to the Gateway's Service."
  type        = string
}

variable "gateway" {
  description = "The in-cluster name of the Service in front of the ingress's proxies (<name>.<namespace>.svc.cluster.local), which CoreDNS answers every name under the zone with, so a client's packet reaches them without leaving the cluster; null resolves the zone's names as the world does."
  type        = string
  default     = null
}

variable "hosts" {
  description = "Every domain the cluster's workloads serve; with a gateway, CoreDNS answers each outside the zone with it too, so an app reaches its own domains inside the cluster."
  type        = list(string)
  default     = []
}

variable "versions" {
  description = "The EKS version and its managed add-ons' versions, each at its pinned version (each add-on's version without its v)."
  type        = map(string)
  default = {
    eks                    = "1.36"
    eks-vpc-cni            = "1.23.4-eksbuild.3"
    eks-kube-proxy         = "1.36.0-eksbuild.77"
    eks-coredns            = "1.14.7-eksbuild.48"
    eks-pod-identity-agent = "1.5.0-eksbuild.3"
  }
}

variable "charts" {
  description = "The upstream charts this module installs, each at its pinned version."
  type = map(object({
    repository = string
    chart      = string
    version    = string
  }))
  default = {
    aws-load-balancer-controller = { repository = "https://aws.github.io/eks-charts", chart = "aws-load-balancer-controller", version = "3.8.0" }
  }
}

variable "images" {
  description = "The images this module runs, each pinned by digest."
  type        = map(string)
  default = {
    aws-load-balancer-controller = "public.ecr.aws/eks/aws-load-balancer-controller:v3.8.0@sha256:60c0aa5c56bbe7b5120434443696001faf2dfb5346fde520fc0503fb2a8e53ad"
  }
}

variable "offsite" {
  description = "The client's off-site store in the paired region, which the backup service writes to: the region's own S3 when no endpoint is given; null for none. pair is the region the cluster's own site copies its managed databases' backups to, where the cluster runs at another site than the store's partner; the store's region otherwise."
  type = object({
    endpoint = optional(string)
    bucket   = string
    region   = string
    pair     = optional(string)
  })
  default = null
}

variable "chart_archives" {
  description = "A directory of chart archives (<chart>-<version>.tgz) to install from instead of the repositories; null fetches each chart."
  type        = string
  default     = null
}

variable "chart_home" {
  description = "The directory holding the repository's charts tree, relative to the directory OpenTofu runs in: the local charts of the helpers this module calls are at <kind>/<module>/<chart> below it."
  type        = string
  nullable    = false
}

variable "accelerators" {
  description = "Each accelerator a pool may name: the EC2 instance type with one of its GPUs, on AL2023's NVIDIA image, which carries the driver and the container toolkit."
  type = map(object({
    instance_type = string
  }))
  default = {
    nvidia-l4 = { instance_type = "g6.xlarge" }
    nvidia-t4 = { instance_type = "g4dn.xlarge" }
  }
}

variable "deletion_protection" {
  description = "Whether EKS refuses to delete the cluster, which a destroy then fails on until it is lifted: on for a client's cluster, off for a short-lived test cluster, which its teardown destroys."
  type        = bool
  default     = true
}
