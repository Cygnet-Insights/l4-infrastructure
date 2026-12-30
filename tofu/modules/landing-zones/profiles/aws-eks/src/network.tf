locals {
  zones       = slice(sort(data.aws_availability_zones.this.names), 0, 3)
  cluster_tag = { "kubernetes.io/cluster/${var.cluster_name}" = "shared" }
  nat         = var.size == "standard" ? length(local.zones) : 1
}

# The region's own availability zones alone, never a Local or Wavelength Zone, which a region's account opts into
# (opt-in-not-required), and never use1-az3, which EKS refuses and whose letter differs per account.
data "aws_availability_zones" "this" {
  state            = "available"
  exclude_zone_ids = ["use1-az3"]
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

# A VPC of its own across three availability zones: public subnets for the Gateway's network load balancer and the
# NAT gateways, which the Load Balancer Controller finds by their elb tag, and private ones, /19 each, for the nodes
# and every pod, which the VPC CNI gives a VPC address of its own. Nothing on a node is reachable from outside: the
# load balancer reaches the proxies by their pod addresses, and the nodes leave through NAT, one per zone on a
# standard environment and one in all on a small one.
resource "aws_vpc" "this" {
  cidr_block           = var.network_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = merge(local.cluster_tag, { Name = var.cluster_name })
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = var.cluster_name }
}

resource "aws_subnet" "public" {
  count             = length(local.zones)
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.network_cidr, 8, count.index + 1)
  availability_zone = local.zones[count.index]
  tags              = merge(local.cluster_tag, { Name = "${var.cluster_name}-public-${local.zones[count.index]}", "kubernetes.io/role/elb" = "1" })
}

resource "aws_subnet" "private" {
  count             = length(local.zones)
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.network_cidr, 3, count.index + 1)
  availability_zone = local.zones[count.index]
  tags              = merge(local.cluster_tag, { Name = "${var.cluster_name}-private-${local.zones[count.index]}", "kubernetes.io/role/internal-elb" = "1" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.cluster_name}-public" }
}

resource "aws_route" "internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  count  = local.nat
  domain = "vpc"
  tags   = { Name = "${var.cluster_name}-nat-${local.zones[count.index]}" }
}

resource "aws_nat_gateway" "this" {
  count         = local.nat
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id
  tags          = { Name = "${var.cluster_name}-${local.zones[count.index]}" }
  depends_on    = [aws_internet_gateway.this]
}

resource "aws_route_table" "private" {
  count  = length(local.zones)
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.cluster_name}-private-${local.zones[count.index]}" }
}

resource "aws_route" "nat" {
  count                  = length(local.zones)
  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[min(count.index, local.nat - 1)].id
}

resource "aws_route_table_association" "private" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# Where an object store's buckets are S3's, S3's regional name answers inside the VPC with an interface endpoint's
# addresses in the private subnets, so a pod's egress names the VPC's range rather than S3's public addresses, which
# change; private DNS for the inbound resolver alone stays off, which would send the VPC's own traffic back out.
resource "aws_security_group" "store_endpoint" {
  count       = var.store_endpoint ? 1 : 0
  name        = "${var.cluster_name}-s3-endpoint"
  description = "The S3 interface endpoint, reached from the cluster alone"
  vpc_id      = aws_vpc.this.id
}

resource "aws_vpc_security_group_ingress_rule" "store_endpoint" {
  count                        = var.store_endpoint ? 1 : 0
  security_group_id            = aws_security_group.store_endpoint[0].id
  description                  = "HTTPS to S3, from pods in the cluster"
  referenced_security_group_id = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}

resource "aws_vpc_endpoint" "store" {
  count               = var.store_endpoint ? 1 : 0
  vpc_id              = aws_vpc.this.id
  service_name        = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.store_endpoint[0].id]
  private_dns_enabled = true
  dns_options {
    private_dns_only_for_inbound_resolver_endpoint = false
  }
  tags = { Name = "${var.cluster_name}-s3" }
}
