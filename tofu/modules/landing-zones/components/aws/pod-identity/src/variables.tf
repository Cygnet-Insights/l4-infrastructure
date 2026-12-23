variable "cluster_name" {
  description = "The EKS cluster the associations belong to, whose name prefixes each role this module makes: the zone's cluster.name."
  type        = string
}

variable "region" {
  description = "The region the cluster and its secrets live in: the zone's facts.region."
  type        = string
}

variable "publishers" {
  description = "The data service ServiceAccounts that publish credentials, each with the {client}/{env}/{service} paths it writes: each gets a role writing exactly those paths, which the bridge's store for it assumes from the ESO controller's role."
  type = list(object({
    namespace       = string
    service_account = string
    paths           = list(string)
  }))
  default = []
  validation {
    condition     = alltrue([for publisher in var.publishers : length(publisher.paths) > 0 && alltrue([for path in publisher.paths : can(regex("^[a-z0-9-]+/[a-z0-9-]+/[a-z0-9-]+$", path))])])
    error_message = "A publisher writes at least one path, each {client}/{env}/{service}."
  }
  validation {
    condition     = length(distinct([for publisher in var.publishers : "${publisher.namespace}/${publisher.service_account}"])) == length(var.publishers) && !contains([for publisher in var.publishers : "${publisher.namespace}/${publisher.service_account}"], "conformance-identity/probe")
    error_message = "One publisher per namespace and ServiceAccount, and none for conformance-identity/probe, which the module associates itself for the identity probe."
  }
}

variable "store_provider" {
  description = "The secret store's provider, ESO's AWS provider for Secrets Manager under the cluster's prefix, which each publisher's provider extends with its own role."
  type = object({
    aws = object({
      service = string
      region  = string
      prefix  = string
    })
  })
}

variable "controller_role" {
  description = "The ESO controller's role, by ARN, which each publisher's role trusts to assume it: the secret store's controller_role."
  type        = string
}

variable "images" {
  description = "The identity probe's image, each pinned by digest."
  type        = map(string)
  default = {
    aws-cli = "public.ecr.aws/aws-cli/aws-cli:2.44.7@sha256:fb403a66a6ff9d8b166a20c18e6904b04aa25fcf8f27ce748752dcffece394f7"
  }
}

variable "workloads" {
  description = "The ServiceAccounts of the workloads with an identity of their own (cloudIdentity), each by its namespace: each gets an IAM role of its own, trusting EKS Pod Identity alone and holding no policy, and its association. Their rights are the client's to grant, from the identity output's params.workloads."
  type = list(object({
    namespace       = string
    service_account = string
  }))
  default = []
  validation {
    condition     = length(distinct([for workload in var.workloads : "${workload.namespace}/${workload.service_account}"])) == length(var.workloads) && !contains([for workload in var.workloads : "${workload.namespace}/${workload.service_account}"], "conformance-identity/probe")
    error_message = "One workload per namespace and ServiceAccount, and none for conformance-identity/probe, which the module associates itself for the identity probe."
  }
}
