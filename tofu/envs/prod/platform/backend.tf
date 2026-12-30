# generated — edit in custom/, not here
# The state, beside the cluster root's in the client's own S3 bucket, under a key of its own, and the cluster root's,
# which this root reads its outputs from. Both are locked by their lockfiles and unversioned, their history copied to
# the off-site bucket after each apply; their credentials come from the environment. Beside a standby, prod and the
# standby each also read the other's platform state, which the same bucket holds: what its data services restore from
# when it takes over prod's names, and, in the standby, prod's zone. Prod comes up first, so it reads the standby's only
# once the bucket holds it, and none until then.
terraform {
  backend "s3" {
    bucket       = "l4-tofu-state"
    key          = "prod/platform/terraform.tfstate"
    region       = "us-west-2"
    use_lockfile = true
    encrypt      = true
  }
}

data "terraform_remote_state" "cluster" {
  backend = "s3"
  config = {
    bucket = "l4-tofu-state"
    key    = "prod/cluster/terraform.tfstate"
    region = "us-west-2"
  }
}
