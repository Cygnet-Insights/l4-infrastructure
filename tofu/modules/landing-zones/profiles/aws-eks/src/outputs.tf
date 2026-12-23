output "kubernetes" {
  description = "How the root's helm provider reaches the cluster: the API's address and CA, and the cluster's name and region, which aws eks get-token signs a short-lived token for at each run, so no credential is stored."
  sensitive   = true
  value = {
    host                   = aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(aws_eks_cluster.this.certificate_authority[0].data)
    cluster_name           = aws_eks_cluster.this.name
    region                 = var.region
  }
}

output "cluster" {
  description = "The cluster: its name, the API's address, and where its CA is read from, for the root's platform outputs."
  value = {
    name     = aws_eks_cluster.this.name
    endpoint = aws_eks_cluster.this.endpoint
    ca_ref   = "tofu-output:_internal.cluster_ca"
  }
}

output "facts" {
  description = "What the root's platform components may read of the zone: its region, the annotations the Load Balancer Controller reads off a LoadBalancer Service, its network (the VPC, the private subnets and the cluster's security group), the VPC's own resolver, which answers the zone's public records past the cluster's rewrite, the region's RDS root CAs, which every workload trusts beside the public roots, how a client outside runs curl, and the CIS benchmark its nodes are held to weekly, EKS's, on a worker, the control plane being AWS's; no api_server, since the control plane is AWS's."
  value = {
    region     = var.region
    api_server = null
    load_balancer = {
      annotations = {
        "service.beta.kubernetes.io/aws-load-balancer-type"            = "external"
        "service.beta.kubernetes.io/aws-load-balancer-nlb-target-type" = "ip"
        "service.beta.kubernetes.io/aws-load-balancer-scheme"          = "internet-facing"
        "service.beta.kubernetes.io/aws-load-balancer-attributes"      = "load_balancing.cross_zone.enabled=true"
      }
    }
    network = {
      vpc_id          = aws_vpc.this.id
      private_subnets = aws_subnet.private[*].id
      security_group  = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
    }
    extra_cas = file("${path.module}/rds-ca/${var.region}.pem")
    resolvers = ["${cidrhost(var.network_cidr, 2)}:53"]
    edge_curl = "curl"
    benchmark = {
      name = "eks-1.8.0"
      runs = [{
        name          = "node"
        targets       = ["node"]
        control_plane = false
        skip          = []
        mounts        = ["/var/lib/kubelet", "/etc/systemd", "/etc/kubernetes"]
      }]
    }
  }
  depends_on = [helm_release.load_balancer_controller, module.gateway_api]
}

output "internal" {
  description = "The zone's own members of the platform outputs' _internal: the cluster's CA."
  sensitive   = true
  value = {
    cluster_ca = base64decode(aws_eks_cluster.this.certificate_authority[0].data)
  }
}

output "offsite" {
  description = "The off-site store the data services copy their backups to, its endpoint, bucket and region: the region's own S3 where the zone names no endpoint; null where it holds none."
  value       = local.offsite
}
