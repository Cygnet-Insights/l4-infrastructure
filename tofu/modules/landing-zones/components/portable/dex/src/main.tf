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
  secrets_chart = "${var.chart_home}/landing-zones/components/portable/dex/secrets"
  issuer        = "https://login.${var.zone}"
  conformance   = "conformance@${var.zone}"
  clients       = concat(var.clients, var.sign_in_clients)
  client_env    = { for client in local.clients : client.id => "CLIENT_SECRET_${upper(replace(client.id, "-", "_"))}" }
  accounts      = { for account in var.accounts : account.email => account }
}

resource "random_password" "conformance" {
  length  = 32
  special = false
}

resource "random_uuid" "conformance" {}

resource "random_password" "client" {
  for_each = local.client_env
  length   = 48
  special  = false
}

resource "random_password" "account" {
  for_each = local.accounts
  length   = 32
  special  = false
}

resource "random_uuid" "account" {
  for_each = local.accounts
}

resource "helm_release" "secrets" {
  name             = "login-secrets"
  namespace        = "login"
  create_namespace = true
  chart            = local.secrets_chart
  values = [yamlencode({
    conformance = { username = local.conformance }
    accounts    = base64encode("[]")
    checksum    = sha256(join("", [for file in sort(fileset(local.secrets_chart, "**")) : filesha256("${local.secrets_chart}/${file}")]))
  })]
  set_sensitive = concat(
    [{ name = "conformance.password", value = random_password.conformance.result }],
    [for name in sort(keys(nonsensitive(var.connector_secrets))) : { name = "connectorSecrets.${name}", value = var.connector_secrets[name] }],
    [for id in sort(keys(local.client_env)) : { name = "clientSecrets.${local.client_env[id]}", value = random_password.client[id].result }],
    [for json in local.accounts == {} ? [] : [jsonencode([for email in sort(keys(local.accounts)) : { email = email, password = random_password.account[email].result }])] : { name = "accounts", value = base64encode(json) }],
  )

  lifecycle {
    precondition {
      condition     = fileexists("${local.secrets_chart}/Chart.yaml")
      error_message = "No Helm chart at ${local.secrets_chart}."
    }
  }
}

# Dex with its state in Kubernetes CRDs, so the zone needs no database; its password database holds conformance's
# account, in group conformance, neither of which RBAC grants anything but a self-review, and a test rig's extra
# accounts where it gives some; people sign in through the connectors. Beside kubectl's public client, the cluster's
# own apps are confidential clients, each reading its secret from Secret login-clients through its environment.
resource "helm_release" "dex" {
  name       = "dex"
  namespace  = "login"
  repository = local.chart["dex"].repository
  chart      = local.chart["dex"].chart
  version    = local.chart["dex"].version
  values = [yamlencode({
    image = regex("^(?P<repository>[^@]+):[^:@]+@(?P<digest>sha256:[0-9a-f]{64})$", var.images.dex)
    config = {
      issuer           = local.issuer
      storage          = { type = "kubernetes", config = { inCluster = true } }
      enablePasswordDB = true
      oauth2           = { passwordConnector = "local", skipApprovalScreen = true }
      expiry           = { idTokens = local.token_lifetime }
      staticClients = concat(
        [{ id = local.client_id, name = "Kubernetes", public = true, redirectURIs = ["http://localhost:8000", "http://localhost:18000"] }],
        [for client in local.clients : { id = client.id, name = client.name, redirectURIs = client.redirect_uris, secretEnv = local.client_env[client.id] }],
      )
      staticPasswords = concat(
        [{
          email    = local.conformance
          username = "conformance"
          hash     = random_password.conformance.bcrypt_hash
          userID   = random_uuid.conformance.result
          groups   = ["conformance"]
        }],
        [for email in sort(keys(local.accounts)) : {
          email    = email
          username = replace(replace(email, "@", "-"), ".", "-")
          hash     = random_password.account[email].bcrypt_hash
          userID   = random_uuid.account[email].result
          groups   = local.accounts[email].groups
        }],
      )
      connectors = var.connectors
    }
    envFrom = [{ secretRef = { name = "login-connectors" } }, { secretRef = { name = "login-clients" } }]
    httpRoute = {
      enabled    = true
      parentRefs = [{ name = "platform", namespace = "platform-system" }]
      hostnames  = ["login.${var.zone}"]
    }
    podSecurityContext = { runAsNonRoot = true, runAsUser = 1001, runAsGroup = 1001, seccompProfile = { type = "RuntimeDefault" } }
    securityContext    = { allowPrivilegeEscalation = false, readOnlyRootFilesystem = true, capabilities = { drop = ["ALL"] } }
    volumes            = [{ name = "tmp", emptyDir = {} }]
    volumeMounts       = [{ name = "tmp", mountPath = "/tmp" }]
    resources          = { requests = { cpu = "10m", memory = "32Mi" }, limits = { memory = "128Mi" } }
  })]
  timeout    = 600
  depends_on = [helm_release.secrets]
}

locals {
  # The OIDC client the API server's tokens are issued to, its audience; public, since kubectl's login plugin holds no secret.
  client_id = "kubernetes"
  # How long an ID token is valid; a short one keeps a stolen kubeconfig short-lived.
  token_lifetime = "1h"
}
