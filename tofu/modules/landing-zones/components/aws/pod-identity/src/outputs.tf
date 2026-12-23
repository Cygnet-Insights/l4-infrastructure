output "identity" {
  description = "How a workload proves who it is, the platform output identity: EKS Pod Identity associations made in tofu, so no ServiceAccount carries an annotation; params.workloads holds each workload's own role, its name and ARN, by namespace/serviceaccount, for the client's grants."
  value = {
    mode   = "pod-identity"
    params = { workloads = { for key, role in aws_iam_role.workload : key => { role = role.name, arn = role.arn } } }
  }
  depends_on = [aws_eks_pod_identity_association.probe, aws_eks_pod_identity_association.workload]
}

output "publisher_providers" {
  description = "Each publisher's provider, by its store's name, publish-<namespace>-<serviceaccount>: the store's own, assuming the publisher's role, so the store writes exactly its paths. Its PushSecrets make each secret, so they delete it as they go (deletion Delete)."
  value = {
    for key, publisher in local.publishers : "publish-${publisher.namespace}-${publisher.service_account}" => {
      namespace       = publisher.namespace
      service_account = publisher.service_account
      deletion        = "Delete"
      provider        = { aws = merge(var.store_provider.aws, { role = aws_iam_role.publisher[key].arn }) }
    }
  }
  depends_on = [aws_iam_role_policy.publisher]
}

output "probe" {
  description = "The identity probe: aws-cli, which reads the sentinel with the probe ServiceAccount's own Pod Identity credentials and prints its value."
  value = {
    image   = var.images["aws-cli"]
    command = "aws secretsmanager get-secret-value --region ${var.region} --secret-id ${local.sentinel} --query SecretString --output text | sed -n 's/.*\"sentinel\" *: *\"\\([^\"]*\\)\".*/\\1/p'"
  }
  depends_on = [aws_eks_pod_identity_association.probe, aws_iam_role_policy.probe]
}
