output "secret_store" {
  description = "The store behind ClusterSecretStore platform, the platform output secret_store: Secrets Manager in the cluster's region, which the bridge signs in to as the ESO controller through Pod Identity."
  value = {
    kind     = "aws-sm"
    address  = "https://secretsmanager.${var.region}.amazonaws.com"
    auth_ref = "pod-identity:external-secrets/external-secrets"
  }
  depends_on = [aws_eks_pod_identity_association.controller, aws_iam_role_policy.controller]
}

output "store_provider" {
  description = "ClusterSecretStore platform's provider for this store: ESO's AWS provider for Secrets Manager under the cluster's prefix, signing in with the controller's own Pod Identity credentials, so it names no auth."
  value = {
    aws = {
      service = "SecretsManager"
      region  = var.region
      prefix  = local.prefix
    }
  }
  depends_on = [aws_eks_pod_identity_association.controller, aws_iam_role_policy.controller]
}

output "controller_role" {
  description = "The ESO controller's role, which each publisher's role trusts to assume it."
  value       = aws_iam_role.controller.arn
}
