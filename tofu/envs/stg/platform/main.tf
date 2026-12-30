# generated — edit in custom/, not here
# This environment's platform root: the platform components on the cluster ../cluster made (storage, the gateway,
# DNS, certificates, the secret store, workload identity, the sign-in broker), the data services, Argo CD, and your
# own additions in custom/tofu/envs/<env>. It reads the cluster root's outputs from that root's state (backend.tf),
# so apply the cluster root first. Every module is copied once under tofu/modules/ and hashed in modules.lock.json;
# each installs its local charts from the repository's charts/, which chart_home names from here.
locals {
  chart_home = "../../../../charts"
  zone       = data.terraform_remote_state.cluster.outputs

  # What the platform gives everything that runs on it (outputs.tf): the cluster from the cluster root, the zone's own
  # members, and what each component gives.
  platform = {
    cluster_endpoint = local.zone.cluster.endpoint
    cluster_ca_ref   = local.zone.cluster.ca_ref
    identity         = module.identity.identity
    secret_store     = module.secret_store.secret_store
    storage_classes  = module.storage.storage_classes
    gateway_class    = module.ingress.gateway_class
    dns              = { zone = local.zone.dns_zone, provider = module.dns.provider, solver = module.certs.solver }
    oidc_issuer      = module.login.issuer_url
    _internal = merge(local.zone.internal, {
      conformance = {
        zone             = local.zone.dns_zone
        edge_curl        = local.zone.facts.edge_curl
        identity_image   = module.identity.probe.image
        identity_command = module.identity.probe.command
        benchmark        = module.benchmark.name
        oidc_token_command = join("; ", [
          "password=\"$(kubectl -n ${module.login.conformance.namespace} get secret ${module.login.conformance.secret} -o jsonpath='{.data.password}' | base64 -d)\"",
          "${local.zone.facts.edge_curl} -fsS ${module.login.issuer_url}/token -d grant_type=password -d client_id=${module.login.client_id} -d 'scope=openid email groups' --data-urlencode username=${module.login.conformance.username} --data-urlencode \"password=$password\" | jq -r .id_token",
        ])
      }
    })
  }
}

# EKS trusts the issuer for human access once it answers publicly, which EKS's association needs: the applying
# machine, outside the cluster, waits for its discovery document, then the cluster associates it, its claims prefixed
# as every zone's are. Its first try comes before the name's record exists, and every resolver on the way keeps that
# "no such name" for the DNS zone's negative TTL, half an hour on many zones, so the wait runs 40 minutes to outlast it.
resource "terraform_data" "issuer" {
  input = module.login.issuer_url
  provisioner "local-exec" {
    command     = "for attempt in $(seq 1 240); do curl -fsS --max-time 10 \"$ISSUER/.well-known/openid-configuration\" >/dev/null && exit 0; sleep 10; done; echo \"$ISSUER never answered publicly\" >&2; exit 1"
    environment = { ISSUER = self.input }
  }
}

resource "aws_eks_identity_provider_config" "login" {
  cluster_name = local.zone.cluster.name
  oidc {
    identity_provider_config_name = "login"
    issuer_url                    = terraform_data.issuer.output
    client_id                     = module.login.client_id
    username_claim                = "email"
    username_prefix               = "oidc:"
    groups_claim                  = "groups"
    groups_prefix                 = "oidc:"
  }
  timeouts {
    create = "40m"
    delete = "40m"
  }
}

module "storage" {
  source       = "../../../modules/landing-zones/components/aws/ebs-csi/src"
  chart_home   = local.chart_home
  cluster_name = local.zone.cluster.name
  network      = local.zone.facts.network
}

module "ingress" {
  source              = "../../../modules/landing-zones/components/portable/envoy-gateway/src"
  chart_home          = local.chart_home
  zone                = local.zone.dns_zone
  service_annotations = local.zone.facts.load_balancer.annotations
  hosts               = ["app.stg.l4.example.com", "site.stg.l4.example.com"]
}

module "dns" {
  source       = "../../../modules/landing-zones/components/aws/route53/src"
  chart_home   = local.chart_home
  zone         = local.zone.dns_zone
  cluster_name = local.zone.cluster.name
  region       = local.zone.facts.region
  depends_on   = [module.ingress]
}

module "certs" {
  source                = "../../../modules/landing-zones/components/portable/cert-manager/src"
  chart_home            = local.chart_home
  zone                  = local.zone.dns_zone
  acme                  = { email = var.acme_email }
  dns01                 = module.dns.dns01
  credentials           = module.dns.credentials
  extra_cas             = local.zone.facts.extra_cas
  recursive_nameservers = local.zone.facts.resolvers
  gateway               = { namespace = module.ingress.namespace, secret = "platform-tls" }
  depends_on            = [module.storage]
  hosts                 = ["app.stg.l4.example.com", "site.stg.l4.example.com"]
}

module "secret_store" {
  source       = "../../../modules/landing-zones/components/aws/secrets-manager/src"
  cluster_name = local.zone.cluster.name
  region       = local.zone.facts.region
}

module "identity" {
  source          = "../../../modules/landing-zones/components/aws/pod-identity/src"
  cluster_name    = local.zone.cluster.name
  region          = local.zone.facts.region
  publishers      = flatten([[{ namespace = "platform-system", service_account = "offsite", paths = ["l4/stg/offsite"] }]])
  store_provider  = module.secret_store.store_provider
  controller_role = module.secret_store.controller_role
  depends_on      = [module.secret_store]
}

module "bridge" {
  source              = "../../../modules/landing-zones/shared/eso/src"
  chart_home          = local.chart_home
  provider_spec       = module.secret_store.store_provider
  publishers          = module.identity.publisher_providers
  offsite             = merge(local.zone.offsite, { path = "l4/stg/offsite" })
  offsite_credentials = { access_key = var.offsite_access_key, secret_key = var.offsite_secret_key }
  depends_on          = [module.ingress]
}

module "runtime" {
  source         = "../../../modules/landing-zones/shared/runtime/src"
  metrics_server = !try(local.zone.facts.metrics_api, false)
  depends_on     = [module.ingress, module.certs]
}

module "benchmark" {
  source     = "../../../modules/landing-zones/shared/benchmark/src"
  benchmark  = local.zone.facts.benchmark
  chart_home = local.chart_home
  depends_on = [module.runtime]
}

module "login" {
  source     = "../../../modules/landing-zones/components/portable/dex/src"
  chart_home = local.chart_home
  zone       = local.zone.dns_zone
  connectors = [
    {
      type = "github"
      id   = "github"
      name = "GitHub"
      config = merge({
        clientID      = var.github_client_id
        clientSecret  = "$GITHUB_CLIENT_SECRET"
        redirectURI   = "https://login.${local.zone.dns_zone}/callback"
        teamNameField = "slug"
      }, { for organization in compact([var.github_organization]) : "orgs" => [{ name = organization }] })
    },
  ]
  connector_secrets = {
    GITHUB_CLIENT_SECRET = var.github_client_secret
  }
  depends_on = [module.ingress, module.certs]
}

module "gitops" {
  source             = "../../../modules/delivery/argocd/src"
  chart_home         = local.chart_home
  repository         = { url = "git@github.com:cygnet-insights/l4-infrastructure.git" }
  store_path         = "l4/stg/gitops"
  root               = var.gitops_root
  hold               = var.gitops_hold
  app_namespaces     = ["l4-stg"]
  preview_namespaces = ["l4-stg-pr-*"]
  namespaced_kinds = [
    { group = "", kind = "ConfigMap" },
    { group = "", kind = "LimitRange" },
    { group = "", kind = "PersistentVolumeClaim" },
    { group = "", kind = "ResourceQuota" },
    { group = "", kind = "Service" },
    { group = "", kind = "ServiceAccount" },
    { group = "apps", kind = "Deployment" },
    { group = "apps", kind = "StatefulSet" },
    { group = "argoproj.io", kind = "Rollout" },
    { group = "autoscaling", kind = "HorizontalPodAutoscaler" },
    { group = "autoscaling.k8s.io", kind = "VerticalPodAutoscaler" },
    { group = "batch", kind = "CronJob" },
    { group = "batch", kind = "Job" },
    { group = "cert-manager.io", kind = "Certificate" },
    { group = "cilium.io", kind = "CiliumNetworkPolicy" },
    { group = "external-secrets.io", kind = "ExternalSecret" },
    { group = "gateway.networking.k8s.io", kind = "GRPCRoute" },
    { group = "gateway.networking.k8s.io", kind = "HTTPRoute" },
    { group = "keda.sh", kind = "ScaledObject" },
    { group = "monitoring.coreos.com", kind = "ServiceMonitor" },
    { group = "networking.k8s.io", kind = "NetworkPolicy" },
    { group = "policy", kind = "PodDisruptionBudget" },
    { group = "rbac.authorization.k8s.io", kind = "Role" },
    { group = "rbac.authorization.k8s.io", kind = "RoleBinding" },
  ]
  depends_on = [module.bridge, module.runtime]
}

module "custom" {
  source = "../../../../custom/tofu/envs/stg"
  platform = {
    cluster_endpoint = local.platform.cluster_endpoint
    cluster_ca_ref   = local.platform.cluster_ca_ref
    identity         = local.platform.identity
    secret_store     = local.platform.secret_store
    storage_classes  = local.platform.storage_classes
    gateway_class    = local.platform.gateway_class
    dns              = local.platform.dns
    oidc_issuer      = local.platform.oidc_issuer
    _internal        = local.platform._internal
  }
}

# Last of all, the platform's version this root and the cluster root were applied at, the cluster root's as its state
# records it, so applying them out of order shows. The cluster's live checks compare both with the version Argo CD
# runs: after an upgrade's merge, apply this environment's cluster root, then this one, before it counts as running it.
resource "helm_release" "applied" {
  name       = "platform-applied"
  namespace  = "argocd"
  chart      = "${local.chart_home}/delivery/argocd/applied"
  values     = [yamlencode({ cluster = try(local.zone.applied, "none"), platform = "0.1.0" })]
  depends_on = [module.benchmark, module.bridge, module.certs, module.dns, module.gitops, module.identity, module.ingress, module.login, module.runtime, module.secret_store, module.storage, module.custom]
}
