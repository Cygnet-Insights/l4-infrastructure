# generated — edit in custom/, not here
# This environment's cluster root: the landing zone alone, its network, its cluster and its nodes, and the charts it
# installs itself. Apply it first: the platform root beside it, ../platform, reads its outputs from this root's state.
# Every module is copied once under tofu/modules/ and hashed in modules.lock.json; each installs its local charts from
# the repository's charts/, which chart_home names from here.
locals {
  chart_home = "../../../../charts"
  offsite    = { bucket = "l4-offsite", region = "us-west-2" }
}

module "zone" {
  source              = "../../../modules/landing-zones/profiles/aws-eks/src"
  chart_home          = local.chart_home
  cluster_name        = "l4-prod"
  region              = "us-east-1"
  size                = "small"
  nodes               = { control_plane = 0, workers = 2 }
  admin_cidrs         = var.admin_cidrs
  admins              = var.admins
  deletion_protection = var.deletion_protection
  zone                = var.zone
  gateway             = "platform.envoy-gateway-system.svc.cluster.local"
  hosts               = ["app.l4.example.com", "site.l4.example.com"]
  offsite             = { bucket = local.offsite.bucket, region = local.offsite.region }
  sandbox             = false
  budget              = { amount = "581", currency = "USD" }
  budget_emails       = var.budget_emails
}
