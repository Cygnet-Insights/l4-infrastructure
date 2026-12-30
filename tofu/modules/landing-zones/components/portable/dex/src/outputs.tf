output "issuer_url" {
  description = "The issuer the API server trusts for human access, the platform output oidc_issuer."
  value       = local.issuer
  depends_on  = [helm_release.dex]
}

output "client_id" {
  description = "The audience the API server accepts, its KubeAuthenticationConfig's."
  value       = local.client_id
}

output "conformance" {
  description = "Where the conformance account's credentials are read from to fetch a token: the namespace and Secret, keys username and password."
  value       = { namespace = "login", secret = "login-conformance", username = local.conformance }
  depends_on  = [helm_release.secrets]
}

output "clients" {
  description = "Each client's secret by its id, for the app that signs people in through it."
  value       = { for id, password in random_password.client : id => password.result }
  sensitive   = true
}

output "accounts" {
  description = "Where the extra accounts' passwords are read from: the namespace, the Secret and its key, a JSON list of email and password."
  value       = { namespace = "login", secret = "login-accounts", key = "accounts.json" }
  depends_on  = [helm_release.secrets]
}
