# generated — edit in custom/, not here
# The state, in the client's own S3 bucket in the off-site region: locked by its lockfile and, as on every zone,
# unversioned, its history copied to the off-site bucket after each apply. Its credentials come from the environment,
# never from a file here; README.md says how to make the bucket.
terraform {
  backend "s3" {
    bucket       = "l4-tofu-state"
    key          = "prod/cluster/terraform.tfstate"
    region       = "us-west-2"
    use_lockfile = true
    encrypt      = true
  }
}
