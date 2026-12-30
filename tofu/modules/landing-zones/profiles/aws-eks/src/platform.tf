locals {
  chart = {
    for name, pin in var.charts : name => (
      var.chart_archives == null
      ? { repository = pin.repository, chart = pin.chart, version = pin.version }
      : { repository = null, chart = "${var.chart_archives}/${pin.chart}-${pin.version}.tgz", version = null }
    )
  }
  controller = regex("^(?P<repository>[^@]+):(?P<tag>[^:@]+@sha256:[0-9a-f]{64})$", var.images["aws-load-balancer-controller"])
  lb_crds    = "${var.chart_home}/landing-zones/profiles/aws-eks/load-balancer-crds"

  # The off-site store in the paired region: the region's own S3 where the zone names no endpoint, which the platform
  # publishes in the objectstore shape with its endpoint written out, below the Kubernetes line. pair is where this
  # site's managed databases copy their backups: the store's region, or the cluster's own pair at a second site.
  offsite = var.offsite == null ? null : {
    endpoint = coalesce(var.offsite.endpoint, "https://s3.${var.offsite.region}.amazonaws.com")
    bucket   = var.offsite.bucket
    region   = var.offsite.region
    pair     = coalesce(var.offsite.pair, var.offsite.region)
  }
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

# The AWS Load Balancer Controller, AWS's recommended way to EKS load balancers: a network load balancer for each
# LoadBalancer Service, Gateway platform's proxies' among them, reaching the pods by address. It acts with the IAM
# policy its release publishes, vendored as lbc-iam-policy.json at its pin, through a Pod Identity association, and
# names its region and VPC, since no pod reaches the instance metadata. Its own Gateway API controllers are off:
# the ingress implementation serves Gateway platform. No IngressClass: the Gateway API alone.
resource "aws_iam_policy" "load_balancer_controller" {
  name   = "${var.cluster_name}-load-balancer-controller"
  policy = file("${path.module}/lbc-iam-policy.json")
}

resource "aws_iam_role" "load_balancer_controller" {
  name               = "${var.cluster_name}-load-balancer-controller"
  assume_role_policy = data.aws_iam_policy_document.pod_identity.json
}

resource "aws_iam_role_policy_attachment" "load_balancer_controller" {
  role       = aws_iam_role.load_balancer_controller.name
  policy_arn = aws_iam_policy.load_balancer_controller.arn
}

resource "aws_eks_pod_identity_association" "load_balancer_controller" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
  role_arn        = aws_iam_role.load_balancer_controller.arn
}

# The controller's CRDs, vendored at its pin into a chart of their own, since Helm installs a chart's crds/ once and
# never upgrades them, and its releases change them: released before the controller, whose release skips them. It
# adopts the CRDs a cluster made before it holds, each kept through an uninstall.
resource "helm_release" "load_balancer_crds" {
  name           = "aws-load-balancer-controller-crds"
  namespace      = "kube-system"
  chart          = local.lb_crds
  take_ownership = true
  values         = [yamlencode({ checksum = sha256(join("", [for file in sort(fileset(local.lb_crds, "**")) : filesha256("${local.lb_crds}/${file}")])) })]
  depends_on     = [aws_eks_addon.coredns]

  lifecycle {
    precondition {
      condition     = fileexists("${local.lb_crds}/Chart.yaml")
      error_message = "No Helm chart at ${local.lb_crds}."
    }
  }
}

resource "helm_release" "load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = local.chart["aws-load-balancer-controller"].repository
  chart      = local.chart["aws-load-balancer-controller"].chart
  version    = local.chart["aws-load-balancer-controller"].version
  skip_crds  = true
  values = [yamlencode({
    clusterName                 = aws_eks_cluster.this.name
    region                      = var.region
    vpcId                       = aws_vpc.this.id
    replicaCount                = 2
    image                       = { repository = local.controller.repository, tag = local.controller.tag }
    serviceAccount              = { create = true, name = "aws-load-balancer-controller" }
    createIngressClassResource  = false
    controllerConfig            = { featureGates = { ALBGatewayAPI = false, NLBGatewayAPI = false } }
    enableServiceMutatorWebhook = true
  })]
  depends_on = [aws_eks_pod_identity_association.load_balancer_controller, aws_iam_role_policy_attachment.load_balancer_controller, aws_eks_addon.coredns, helm_release.load_balancer_crds]
}

# The substrate the platform components run on: the Gateway API's standard-channel CRDs, every zone's, before any
# ingress.
# RuntimeClass sandbox, where a spec runs a privileged workload: Nitro Sandboxes' isolated mode, on the nodes Auto
# Mode makes, since the managed workers run none.
module "sandbox" {
  count         = var.sandbox ? 1 : 0
  source        = "../../../shared/sandbox/src"
  chart_home    = var.chart_home
  handler       = var.sandbox_handler
  node_selector = { "eks.amazonaws.com/compute-type" = "auto" }
  depends_on    = [aws_eks_cluster.this]
}

module "gateway_api" {
  source     = "../../../shared/gateway-api/src"
  chart_home = var.chart_home
  depends_on = [aws_eks_node_group.workers]
}
