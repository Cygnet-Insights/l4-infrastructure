# generated — edit in custom/, not here
# How the modules reach AWS and the cluster: the client's own account, its credentials from the environment
# (AWS_PROFILE, or AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY), never from a file here, and the cluster's API, from the
# cluster root's outputs, signed in to with a token aws eks get-token makes from those same credentials at each run, so
# no cluster credential is in a file or the state.
provider "aws" {
  region = "us-east-1"
}

provider "helm" {
  kubernetes = {
    host                   = local.zone.kubernetes.host
    cluster_ca_certificate = local.zone.kubernetes.cluster_ca_certificate
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", local.zone.kubernetes.cluster_name, "--region", local.zone.kubernetes.region]
    }
  }
}
