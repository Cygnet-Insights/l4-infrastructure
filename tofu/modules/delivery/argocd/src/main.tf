locals {
  chart = {
    for name, pin in var.charts : name => (
      var.chart_archives != null
      ? { repository = null, chart = "${var.chart_archives}/${pin.chart}-${pin.version}.tgz", version = null }
      : pin.digest != null
      ? { repository = null, chart = "${pin.repository}/${pin.chart}@${pin.digest}", version = null }
      : { repository = pin.repository, chart = pin.chart, version = pin.version }
    )
  }
  redis         = regex("^(?P<repository>[^:@]+):(?P<tag>[^@]+)@(?P<digest>sha256:[0-9a-f]+)$", var.images["redis"])
  bootstrap     = "${var.chart_home}/delivery/argocd/bootstrap"
  build_options = "--enable-helm --load-restrictor LoadRestrictionsNone"
  denied_targets = [
    for namespace in sort(distinct(concat(var.platform_namespaces, var.data_namespaces))) :
    { server = "https://kubernetes.default.svc", namespace = "!${namespace}" }
  ]
  sign_in = var.sign_in == null ? [] : [var.sign_in]
  policy = join("\n", flatten([for each in local.sign_in : concat(
    [for principal in each.admins : "g, ${trimprefix(principal, "group:")}, role:admin"],
    [for principal in each.viewers : "g, ${trimprefix(principal, "group:")}, role:readonly"],
  )]))
}

# Argo CD from its chart repository at the pin: its ApplicationSet CRD is past the repository's file cap, so it
# is never vendored. Its own Dex and notifications are off (the zone's login broker serves people); Redis comes from
# Docker Hub by digest; the default resource exclusions stay as they are; every diff is server-side; and each
# resource's health is kept in its Application, which Argo CD keeps in Redis alone since 3.0, so a reader of the
# Application, docs/SETUP.md's check among them, sees which resource isn't Healthy. With sign_in, a
# second values document publishes it on Gateway platform at its host, TLS ending at the Gateway: it signs people in
# through the zone's issuer as a confidential client, its secret a sensitive setting in Secret argocd-secret, admits
# the admins and viewers alone (no default role, no local admin), and trusts the zone's bundle, the public roots among
# them, so it reaches an issuer whose certificate a private authority signs.
resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = local.chart["argo-cd"].repository
  chart            = local.chart["argo-cd"].chart
  version          = local.chart["argo-cd"].version
  values = concat([yamlencode({
    dex           = { enabled = false }
    notifications = { enabled = false }
    redis         = { image = { repository = local.redis.repository, tag = "${local.redis.tag}@${local.redis.digest}" } }
    configs = {
      cm     = { "kustomize.buildOptions" = local.build_options }
      params = { "controller.diff.server.side" = "true", "controller.resource.health.persist" = "true" }
    }
    })], [for each in local.sign_in : yamlencode({
    configs = {
      cm = {
        url             = "https://${each.host}"
        "admin.enabled" = "false"
        "oidc.config" = yamlencode({
          name            = each.provider_name
          issuer          = each.issuer
          clientID        = each.client_id
          clientSecret    = "$oidcClientSecret"
          requestedScopes = ["openid", "profile", "email", "groups"]
        })
      }
      rbac = {
        "policy.default" = ""
        "policy.csv"     = local.policy
        scopes           = "[groups, email]"
      }
      params = { "server.insecure" = "true" }
    }
    server = {
      httproute = {
        enabled    = true
        parentRefs = [{ name = "platform", namespace = "platform-system" }]
        hostnames  = [each.host]
      }
      env          = [{ name = "SSL_CERT_FILE", value = "/etc/platform/trust/ca.crt" }]
      volumes      = [{ name = "platform-trust", configMap = { name = "platform-trust", optional = true } }]
      volumeMounts = [{ name = "platform-trust", mountPath = "/etc/platform/trust", readOnly = true }]
    }
    })], [for hosts in compact([var.known_hosts]) : yamlencode({
    configs = { ssh = { extraHosts = hosts } }
  })])
  set_sensitive = [for each in local.sign_in : { name = "configs.secret.extra.oidcClientSecret", value = var.sign_in_secret }]
  timeout       = 600

  lifecycle {
    precondition {
      condition     = var.sign_in == null || var.sign_in_secret != null
      error_message = "Signing in through the issuer needs the client's secret, sign_in_secret."
    }
  }
}

# The projects, the repository's Secret and, once its input is set, the root Application.
resource "helm_release" "bootstrap" {
  name      = "argocd-bootstrap"
  namespace = "argocd"
  chart     = local.bootstrap
  values = [yamlencode({
    repository        = var.repository
    storePath         = var.store_path
    chartRepositories = sort(var.chart_repositories)
    deniedTargets     = local.denied_targets
    appNamespaces     = sort(distinct(var.app_namespaces))
    previewNamespaces = sort(distinct(var.preview_namespaces))
    namespacedKinds   = var.namespaced_kinds
    root              = var.root
    hold              = var.hold
    checksum          = sha256(join("", [for file in sort(fileset(local.bootstrap, "**")) : filesha256("${local.bootstrap}/${file}")]))
  })]
  depends_on = [helm_release.argocd]

  lifecycle {
    precondition {
      condition     = fileexists("${local.bootstrap}/Chart.yaml")
      error_message = "No Helm chart at ${local.bootstrap}."
    }
  }
}
