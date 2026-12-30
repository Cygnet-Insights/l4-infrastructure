<!-- generated — edit in custom/, not here -->
# Setting up l4-infrastructure

Each environment's bring-up, and then its removal, as commands. Run every block as it is written, in order, from this
repository's root, in one bash session: no block holds anything to fill in, and each reads only what this repository
names, what you set under "Before you start", and what an earlier block set. A step without a block is yours, in a
browser or an editor. `README.md` says why each step is there; this file says only how.

Nothing here assumes anything but this repository, the accounts it names and the tools below. "Check everything"
tests each of them before anything is made, and lists what is missing with what to do; a later shell starts at "In a
later session".

The `Makefile` runs these same steps, printing each one as it goes: `make check` runs "Before you start", `make stores`
the stores, `make up ENV=<env>` an environment's bring-up until GitOps starts and `make gitops ENV=<env>` the rest,
then `make down ENV=<env>` and `make unstore` the removals; `make help` lists every target. Each target is a new shell,
which takes from "In a later session" what it needs, so export what "Before you start" asks for in your own shell
first, and run a step that is yours where the target prints it.

## Before you start

### Signing in

The tools: `aws`, `tofu`, `kubectl`, `gh`, `jq` and `ssh-keygen`, with `gh` signed in to GitHub as someone who may
add deploy keys to this repository.

Sign in to AWS as yourself, in l4's account, with rights to make the clusters and their buckets: export
your profile as `AWS_PROFILE`, after `aws sso login` where it signs in through IAM Identity Center. The commands here
and OpenTofu read the same credentials, the state's bucket among what they reach.

### The repository

Argo CD reads this repository from `github.com/cygnet-insights/l4-infrastructure` with a deploy key of its
own, so that is where this checkout's commits must be. Once, on GitHub, create `cygnet-insights/l4-infrastructure`, empty,
as someone who administers it, and sign `gh`, GitHub's command line, in as that person with `gh auth login`. Then make
it this checkout's origin (`git remote add origin git@github.com:cygnet-insights/l4-infrastructure.git`), commit everything here, and push
`main`.
Push `prod` from it too (`git push origin main:prod`), which an environment follows.
Protect each branch in the repository's settings, so changes reach it by pull request; protecting a private
repository's branches needs a paid GitHub plan. On `prod`, the branch prod follows, also require one
approval and the approval of a pull request's last push, so no one changes production alone: GitHub never counts an
author's review of their own.

### Your own steps

Outside this shell, once:

- The DNS zone the cluster root's `zone` names, as a public hosted zone in Route 53 in this account, delegated from its
  parent domain.
- A GitHub OAuth app for the sign-in of each environment, made under GitHub's Settings › Developer settings › OAuth
  Apps, by the account or organization whose people sign in: its homepage `https://login.` and then the environment's
  `zone`, and its authorization callback the same with `/callback` after it. Its client ID is that platform root's
  `github_client_id`, and a client secret you generate there is `TF_VAR_github_client_secret`.
- Each other account, app and token the values and secrets below describe.
- Four checks on Healthchecks.io for each environment, which the secrets below name, as README.md's "Monitoring"
  describes them, each with its period and grace.
- A fifth check for each environment whose pull requests get previews, which CI's daily sweep pings, as README.md's
  "Previews" describes it.

### The values only you know

In each root's `terraform.tfvars`, uncomment and set each of these, or export it as `TF_VAR_<name>`:

- `zone`, in `tofu/envs/stg/cluster`: The DNS zone the cluster's Gateway serves, its records kept by the zone's DNS provider.
- `admin_cidrs`, in `tofu/envs/stg/cluster`: The addresses that may reach the Kubernetes API's public endpoint: the client's operators and its CI runners. An empty list lets any address reach it, held by its credentials alone.
- `acme_email`, in `tofu/envs/stg/platform`: The contact on the Let's Encrypt account that issues the zone's certificates.
- `github_client_id`, in `tofu/envs/stg/platform`: The client ID of the GitHub OAuth app for the login broker, whose callback is https://login.<zone>/callback.
- `zone`, in `tofu/envs/prod/cluster`: The DNS zone the cluster's Gateway serves, its records kept by the zone's DNS provider.
- `admin_cidrs`, in `tofu/envs/prod/cluster`: The addresses that may reach the Kubernetes API's public endpoint: the client's operators and its CI runners. An empty list lets any address reach it, held by its credentials alone.
- `budget_emails`, in `tofu/envs/prod/cluster`: Who the account's monthly budget tells, by email, when spending reaches 80 % or 100 % of it, or AWS forecasts the month past it.
- `acme_email`, in `tofu/envs/prod/platform`: The contact on the Let's Encrypt account that issues the zone's certificates.
- `github_client_id`, in `tofu/envs/prod/platform`: The client ID of the GitHub OAuth app for the login broker, whose callback is https://login.<zone>/callback.

### The secrets you export

Export each in this shell; none is ever written to a file here:

- `TF_VAR_github_client_secret`: The client secret of the GitHub OAuth app for the login broker.
- `REGISTRY_USERNAME`: the GitHub user name of the machine account the clusters pull l4's images from
  ghcr.io as, an account of its own rather than a person's.
- `REGISTRY_PASSWORD`: that account's classic personal access token, with the scope `read:packages` alone and an
  expiry within a year: GitHub's registry takes no other kind of token from outside Actions.
- `HEARTBEAT_STG_WATCHDOG`: the ping URL of the check `l4-stg-watchdog`.
- `HEARTBEAT_STG_BACKUP`: the ping URL of the check `l4-stg-backup`.
- `HEARTBEAT_STG_GITOPS`: the ping URL of the check `l4-stg-gitops`.
- `HEARTBEAT_STG_PREVIEWS`: the ping URL of the check `l4-stg-previews`.
- `HEARTBEAT_PROD_WATCHDOG`: the ping URL of the check `l4-prod-watchdog`.
- `HEARTBEAT_PROD_BACKUP`: the ping URL of the check `l4-prod-backup`.
- `HEARTBEAT_PROD_GITOPS`: the ping URL of the check `l4-prod-gitops`.

### Check everything

Nothing in this step makes or changes anything. Each line tests one thing, and the last block lists every one that
failed with what to do, or says `Ready.`: fix what it lists and run the step again until it does. It also reads the
room your account has for each environment, its quotas and what your organization's policies allow, and whether a
deleted object still holds a name the roots make. What only an attempt shows, the cloud's capacity at that moment or a
permission it checks only then, surfaces in the first apply, before anything costly exists.

`ENV`, which `make` sets, names the environment whose branch this checkout must be at; without it, any environment's
branch will do.

```sh
missing=""
check() { eval "$2" >/dev/null 2>&1 || missing="$missing- $1"$'\n'; }
setting() {
  local value
  value="$(sed -n "s/^$2[[:space:]]*=[[:space:]]*//p" "$1/terraform.tfvars" 2>/dev/null | tail -n 1 | sed -e 's/[[:space:]]*#.*$//' -e 's/^"\(.*\)"$/\1/')"
  printf '%s' "${value:-$(printenv "TF_VAR_$2")}"
}
newer() {
  awk -v floor="$1" -v found="$2" 'BEGIN {
    split(floor, a, "."); split(found, b, ".")
    for (i = 1; i <= 3; i++) { if (b[i] + 0 > a[i] + 0) exit 0; if (b[i] + 0 < a[i] + 0) exit 1 }
    exit 0 }'
}
check "run these blocks in bash, not another shell" '[ -n "${BASH_VERSION:-}" ]'
for tool in git curl jq ssh-keygen kubectl tofu; do
  check "install $tool" "command -v $tool"
done
check "install OpenTofu 1.12 or newer" 'newer 1.12 "$(tofu version -json | jq -r .terraform_version)"'
check "set zone in tofu/envs/stg/cluster/terraform.tfvars, or export TF_VAR_zone" '[ -n "$(setting tofu/envs/stg/cluster zone)" ]'
check "set admin_cidrs in tofu/envs/stg/cluster/terraform.tfvars, or export TF_VAR_admin_cidrs" '[ -n "$(setting tofu/envs/stg/cluster admin_cidrs)" ]'
check "set acme_email in tofu/envs/stg/platform/terraform.tfvars, or export TF_VAR_acme_email" '[ -n "$(setting tofu/envs/stg/platform acme_email)" ]'
check "set github_client_id in tofu/envs/stg/platform/terraform.tfvars, or export TF_VAR_github_client_id" '[ -n "$(setting tofu/envs/stg/platform github_client_id)" ]'
check "set zone in tofu/envs/prod/cluster/terraform.tfvars, or export TF_VAR_zone" '[ -n "$(setting tofu/envs/prod/cluster zone)" ]'
check "set admin_cidrs in tofu/envs/prod/cluster/terraform.tfvars, or export TF_VAR_admin_cidrs" '[ -n "$(setting tofu/envs/prod/cluster admin_cidrs)" ]'
check "set budget_emails in tofu/envs/prod/cluster/terraform.tfvars, or export TF_VAR_budget_emails" '[ -n "$(setting tofu/envs/prod/cluster budget_emails)" ]'
check "set acme_email in tofu/envs/prod/platform/terraform.tfvars, or export TF_VAR_acme_email" '[ -n "$(setting tofu/envs/prod/platform acme_email)" ]'
check "set github_client_id in tofu/envs/prod/platform/terraform.tfvars, or export TF_VAR_github_client_id" '[ -n "$(setting tofu/envs/prod/platform github_client_id)" ]'
check "export TF_VAR_github_client_secret" '[ -n "$(printenv TF_VAR_github_client_secret)" ]'
origin="$(git remote get-url origin 2>/dev/null | sed -e 's#^[a-z+]*://##' -e 's#^[^@/]*@##' -e 's#:#/#' -e 's#^ssh\.\([^/]*\)/v3/#\1/#' -e 's#/_git/#/#' -e 's#\.git$##' | tr '[:upper:]' '[:lower:]' || true)"
check "make this checkout's origin github.com/cygnet-insights/l4-infrastructure, the repository Argo CD reads, not ${origin:-nothing}: git remote add origin git@github.com:cygnet-insights/l4-infrastructure.git" '[ "$origin" = "github.com/cygnet-insights/l4-infrastructure" ]'
followed() {
  case "${ENV:-}" in
    stg) echo main ;;
    prod) echo prod ;;
    *) echo main prod ;;
  esac
}
current() {
  local branch head
  head="$(git rev-parse -q --verify HEAD)" || return 1
  for branch in $(followed); do
    [ "$(git ls-remote origin "refs/heads/$branch" | cut -f1)" = "$head" ] && return 0
  done
  return 1
}
check "check out $(followed | sed 's/ / or /g'), the branch ${ENV:-each environment} follows, at origin's commit: git switch to it, then push or pull" current
check "push the branch prod to origin: git push origin main:prod" 'git ls-remote --exit-code origin refs/heads/prod'
```

```sh
check "install the AWS CLI: https://aws.amazon.com/cli/" 'command -v aws'
check "sign in to AWS: export AWS_PROFILE, after aws sso login where it signs in through IAM Identity Center" 'aws sts get-caller-identity'
quota() { { aws service-quotas get-service-quota --region "$1" --service-code "$2" --quota-code "$3" --query 'Quota.Value' --output text 2>/dev/null || true; } | cut -d. -f1 | grep -x '[0-9][0-9]*' || true; }
cpus() { { aws ec2 describe-instance-types --region "$1" --instance-types "$2" --query 'InstanceTypes[0].VCpuInfo.DefaultVCpus' --output text 2>/dev/null || true; } | grep -x '[0-9][0-9]*' || true; }
running() {
  { aws ec2 describe-instances --region "$1" --filters Name=instance-state-name,Values=pending,running --output text \
    --query 'Reservations[].Instances[].[InstanceType, CpuOptions.CoreCount, CpuOptions.ThreadsPerCore]' 2>/dev/null || true; } |
    awk '$1 ~ /^[acdhimrtz]/ { sum += $2 * $3 } END { print sum + 0 }'
}
counted() { { aws ec2 "$@" --output text 2>/dev/null || true; } | grep -x '[0-9][0-9]*' || true; }
region="us-east-1"
standing="$(counted describe-vpcs --region "$region" --filters Name=tag:Name,Values=l4-stg --query 'length(Vpcs)')"
if [ "${standing:-0}" -eq 0 ]; then
  per="$(cpus "$region" t3a.large)"
  need=$(( 2 * ${per:-0} ))
  limit="$(quota "$region" ec2 L-1216C47A)"
  free=$(( ${limit:-0} - $(running "$region") ))
  check "make room for stg's $need vCPUs of on-demand standard instances in $region, where ${free} of the account's quota are free: ask AWS for more in the Service Quotas console (Running On-Demand Standard instances), or stop what runs there" '[ -n "$per" ] && [ -n "$limit" ] && [ "$free" -ge "$need" ]'
  vpcs="$(counted describe-vpcs --region "$region" --query 'length(Vpcs)')"
  vpc_limit="$(quota "$region" vpc L-F678F1CE)"
  check "make room for stg's VPC in $region, which holds ${vpcs:-an unknown number} of the ${vpc_limit:-unknown number} its quota allows: remove one, or ask AWS for more in the Service Quotas console (VPCs per Region)" '[ -n "$vpcs" ] && [ -n "$vpc_limit" ] && [ "$vpcs" -lt "$vpc_limit" ]'
  size="small"
  case "$size" in standard) nat=3 ;; *) nat=1 ;; esac
  addresses="$(counted describe-addresses --region "$region" --query 'length(Addresses)')"
  address_limit="$(quota "$region" ec2 L-0263D0A3)"
  check "make room for stg's $nat NAT gateways' addresses in $region, which holds ${addresses:-an unknown number} of the ${address_limit:-unknown number} Elastic IPs its quota allows: release one, or ask AWS for more in the Service Quotas console (EC2-VPC Elastic IPs)" '[ -n "$addresses" ] && [ -n "$address_limit" ] && [ $(( addresses + nat )) -le "$address_limit" ]'
fi
gpu_limit="$(quota "$region" ec2 L-DB2E81BA)"
check "ask AWS for GPU instances in $region, for stg's 0 accelerated nodes: the Service Quotas console's Running On-Demand G and VT instances, which allows ${gpu_limit:-no} vCPUs" '[ 0 -eq 0 ] || [ "${gpu_limit:-0}" -gt 0 ]'
region="us-east-1"
standing="$(counted describe-vpcs --region "$region" --filters Name=tag:Name,Values=l4-prod --query 'length(Vpcs)')"
if [ "${standing:-0}" -eq 0 ]; then
  per="$(cpus "$region" t3a.large)"
  need=$(( 2 * ${per:-0} ))
  limit="$(quota "$region" ec2 L-1216C47A)"
  free=$(( ${limit:-0} - $(running "$region") ))
  check "make room for prod's $need vCPUs of on-demand standard instances in $region, where ${free} of the account's quota are free: ask AWS for more in the Service Quotas console (Running On-Demand Standard instances), or stop what runs there" '[ -n "$per" ] && [ -n "$limit" ] && [ "$free" -ge "$need" ]'
  vpcs="$(counted describe-vpcs --region "$region" --query 'length(Vpcs)')"
  vpc_limit="$(quota "$region" vpc L-F678F1CE)"
  check "make room for prod's VPC in $region, which holds ${vpcs:-an unknown number} of the ${vpc_limit:-unknown number} its quota allows: remove one, or ask AWS for more in the Service Quotas console (VPCs per Region)" '[ -n "$vpcs" ] && [ -n "$vpc_limit" ] && [ "$vpcs" -lt "$vpc_limit" ]'
  size="small"
  case "$size" in standard) nat=3 ;; *) nat=1 ;; esac
  addresses="$(counted describe-addresses --region "$region" --query 'length(Addresses)')"
  address_limit="$(quota "$region" ec2 L-0263D0A3)"
  check "make room for prod's $nat NAT gateways' addresses in $region, which holds ${addresses:-an unknown number} of the ${address_limit:-unknown number} Elastic IPs its quota allows: release one, or ask AWS for more in the Service Quotas console (EC2-VPC Elastic IPs)" '[ -n "$addresses" ] && [ -n "$address_limit" ] && [ $(( addresses + nat )) -le "$address_limit" ]'
fi
gpu_limit="$(quota "$region" ec2 L-DB2E81BA)"
check "ask AWS for GPU instances in $region, for prod's 0 accelerated nodes: the Service Quotas console's Running On-Demand G and VT instances, which allows ${gpu_limit:-no} vCPUs" '[ 0 -eq 0 ] || [ "${gpu_limit:-0}" -gt 0 ]'
```

```sh
hosted() { aws route53 list-hosted-zones-by-name --dns-name "$1." --max-items 1 --output json 2>/dev/null | jq -r --arg name "$1." '.HostedZones[] | select(.Name == $name and (.Config.PrivateZone | not)) | .Id' || true; }
published() { [ -n "$1" ] && aws route53 list-resource-record-sets --hosted-zone-id "$1" --start-record-name "$2." --max-items 1 --output json | jq -e --arg name "$2." 'any(.ResourceRecordSets[]; .Name == $name)' >/dev/null; }
zone="$(setting tofu/envs/stg/cluster zone)"
check "make a public Route 53 hosted zone for ${zone:-the zone} in this account, delegated from its parent" '[ -n "$(hosted "$zone")" ]'
zone="$(setting tofu/envs/prod/cluster zone)"
check "make a public Route 53 hosted zone for ${zone:-the zone} in this account, delegated from its parent" '[ -n "$(hosted "$zone")" ]'
```

```sh
client="$(setting tofu/envs/stg/platform github_client_id)"
check "give github_client_id in tofu/envs/stg/platform, ${client:-not set yet}, and TF_VAR_github_client_secret from one GitHub OAuth app: GitHub does not know that pair" '[ -n "$client" ] && [ "$(printf "%s:%s" "$client" "$(printenv TF_VAR_github_client_secret)" | base64 | tr -d "\n" | sed "s/^/Authorization: Basic /" | curl -sS -o /dev/null --max-time 20 -w "%{http_code}" -H @- -H "Accept: application/vnd.github+json" -X POST "https://api.github.com/applications/$client/token" -d "{\"access_token\": \"none\"}")" = 404 ]'
client="$(setting tofu/envs/prod/platform github_client_id)"
check "give github_client_id in tofu/envs/prod/platform, ${client:-not set yet}, and TF_VAR_github_client_secret from one GitHub OAuth app: GitHub does not know that pair" '[ -n "$client" ] && [ "$(printf "%s:%s" "$client" "$(printenv TF_VAR_github_client_secret)" | base64 | tr -d "\n" | sed "s/^/Authorization: Basic /" | curl -sS -o /dev/null --max-time 20 -w "%{http_code}" -H @- -H "Accept: application/vnd.github+json" -X POST "https://api.github.com/applications/$client/token" -d "{\"access_token\": \"none\"}")" = 404 ]'
```

```sh
held="$(aws secretsmanager list-secrets --region us-east-1 --include-planned-deletion --filters Key=name,Values=l4-stg/ --query 'SecretList[?DeletedDate].Name' --output text 2>/dev/null | tr '\t' ' ' || true)"
check "free the names a deletion still holds under l4-stg/, ${held}: restore each in the Secrets Manager console, or delete each at once, aws secretsmanager delete-secret --region us-east-1 --force-delete-without-recovery --secret-id with its name" '[ -z "$held" ]'
held="$(aws secretsmanager list-secrets --region us-east-1 --include-planned-deletion --filters Key=name,Values=l4-prod/ --query 'SecretList[?DeletedDate].Name' --output text 2>/dev/null | tr '\t' ' ' || true)"
check "free the names a deletion still holds under l4-prod/, ${held}: restore each in the Secrets Manager console, or delete each at once, aws secretsmanager delete-secret --region us-east-1 --force-delete-without-recovery --secret-id with its name" '[ -z "$held" ]'
```

```sh
check "install gh, GitHub's command line: https://cli.github.com" 'command -v gh'
check "sign gh in to GitHub: gh auth login" 'gh auth status'
check "create cygnet-insights/l4-infrastructure on GitHub, and sign gh in as someone who administers it, which adding a deploy key needs" 'gh api repos/cygnet-insights/l4-infrastructure/keys --silent'
check "set DELIVERY_APP_ID, the delivery app's id, as a variable of cygnet-insights/l4-infrastructure, as README.md's Builds says" 'gh variable get DELIVERY_APP_ID --repo cygnet-insights/l4-infrastructure'
```

```sh
check "export REGISTRY_USERNAME and REGISTRY_PASSWORD, the read credential the clusters pull images from ghcr.io with" '[ -n "$(printenv REGISTRY_USERNAME)" ] && [ -n "$(printenv REGISTRY_PASSWORD)" ]'
check "export HEARTBEAT_STG_WATCHDOG, the https ping URL of the check l4-stg-watchdog" 'printenv HEARTBEAT_STG_WATCHDOG | grep -q "^https://"'
check "export HEARTBEAT_STG_BACKUP, the https ping URL of the check l4-stg-backup" 'printenv HEARTBEAT_STG_BACKUP | grep -q "^https://"'
check "export HEARTBEAT_STG_GITOPS, the https ping URL of the check l4-stg-gitops" 'printenv HEARTBEAT_STG_GITOPS | grep -q "^https://"'
check "export HEARTBEAT_STG_PREVIEWS, the https ping URL of the check l4-stg-previews" 'printenv HEARTBEAT_STG_PREVIEWS | grep -q "^https://"'
check "export HEARTBEAT_PROD_WATCHDOG, the https ping URL of the check l4-prod-watchdog" 'printenv HEARTBEAT_PROD_WATCHDOG | grep -q "^https://"'
check "export HEARTBEAT_PROD_BACKUP, the https ping URL of the check l4-prod-backup" 'printenv HEARTBEAT_PROD_BACKUP | grep -q "^https://"'
check "export HEARTBEAT_PROD_GITOPS, the https ping URL of the check l4-prod-gitops" 'printenv HEARTBEAT_PROD_GITOPS | grep -q "^https://"'
```

```sh
check "set landingZone.storeSuffix in platform.yaml to a few letters or digits of your own, which renames the stores, and render again: the state's bucket l4-tofu-state belongs to someone else" 'case "$(aws s3api head-bucket --bucket l4-tofu-state --region us-west-2 2>&1)" in *403*|*Forbidden*) false ;; esac'
check "set landingZone.storeSuffix in platform.yaml to a few letters or digits of your own, which renames the stores, and render again: the off-site bucket l4-offsite belongs to someone else" 'case "$(aws s3api head-bucket --bucket l4-offsite --region us-west-2 2>&1)" in *403*|*Forbidden*) false ;; esac'
```

```sh
zone="$(setting tofu/envs/stg/cluster zone)"
names="app.stg.l4.example.com site.stg.l4.example.com login.$zone"
for host in $names; do
  check "delete the record at $host in Route 53, or choose another name: the cluster publishes its own there" '! published "$(hosted "$zone")" "$host"'
done
zone="$(setting tofu/envs/prod/cluster zone)"
names="app.l4.example.com site.l4.example.com login.$zone"
for host in $names; do
  check "delete the record at $host in Route 53, or choose another name: the cluster publishes its own there" '! published "$(hosted "$zone")" "$host"'
done
```

```sh
if [ -n "$missing" ]; then printf 'Not ready. Do each of these, then run the check again:\n%s' "$missing"; false; else echo Ready.; fi
```

## Once for l4

### The state's bucket and the off-site bucket

`l4-tofu-state` holds the state, unversioned, since the backend locks it with a lock file; `l4-offsite`
holds the backups and the state's history, versioned, each old version deleted after 90 days:

```sh
aws s3api create-bucket --bucket l4-tofu-state --region us-west-2 --create-bucket-configuration LocationConstraint=us-west-2
aws s3api create-bucket --bucket l4-offsite --region us-west-2 --create-bucket-configuration LocationConstraint=us-west-2
aws s3api put-bucket-versioning --bucket l4-offsite --region us-west-2 --versioning-configuration Status=Enabled
aws s3api put-bucket-lifecycle-configuration --bucket l4-offsite --region us-west-2 \
  --lifecycle-configuration '{"Rules": [{"ID": "noncurrent-90-days", "Status": "Enabled", "Filter": {}, "NoncurrentVersionExpiration": {"NoncurrentDays": 90}}]}'
```

### The off-site key

An IAM user allowed `l4-offsite` and no other, and its access key, which the backups write with:

```sh
aws iam create-user --user-name l4-offsite
aws iam put-user-policy --user-name l4-offsite --policy-name offsite --policy-document '{"Version": "2012-10-17", "Statement": [{"Effect": "Allow", "Action": ["s3:ListBucket", "s3:ListBucketVersions", "s3:GetBucketLocation"], "Resource": "arn:aws:s3:::l4-offsite"}, {"Effect": "Allow", "Action": ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:DeleteObject"], "Resource": "arn:aws:s3:::l4-offsite/*"}]}'
read -r TF_VAR_offsite_access_key TF_VAR_offsite_secret_key < <(aws iam create-access-key --user-name l4-offsite --query 'AccessKey.[AccessKeyId, SecretAccessKey]' --output text)
export TF_VAR_offsite_access_key TF_VAR_offsite_secret_key
```

The key's two halves are now `TF_VAR_offsite_access_key` and `TF_VAR_offsite_secret_key`, never printed. Every
apply of a platform root reads them, and the platform keeps them in the cluster's secret store, where "In a later
session" reads them back.

### The previews' branch

Each pull request's previews are files CI writes on branch `previews`. Argo CD reads it from each environment's first
sync and marks the previews unhealthy while it is missing, so start it here, empty, from this checkout. A ruleset then
lets nobody but the delivery app make, push to or delete it, so only CI decides what runs there; rulesets on a
private repository need a paid GitHub plan. Running this again keeps the branch and updates the ruleset:

```sh
git ls-remote --exit-code origin refs/heads/previews >/dev/null \
  || git push origin "$(git commit-tree "$(git hash-object -w -t tree /dev/null)" -m "Start the previews branch"):refs/heads/previews"
ruleset="$(jq -n --argjson app "$(gh variable get DELIVERY_APP_ID --repo cygnet-insights/l4-infrastructure)" '{name: "previews", target: "branch", enforcement: "active", conditions: {ref_name: {include: ["refs/heads/previews"], exclude: []}}, rules: [{type: "creation"}, {type: "update", parameters: {update_allows_fetch_and_merge: false}}, {type: "deletion"}, {type: "non_fast_forward"}], bypass_actors: [{actor_id: $app, actor_type: "Integration", bypass_mode: "always"}]}')"
existing="$(gh api repos/cygnet-insights/l4-infrastructure/rulesets --jq '.[] | select(.name == "previews") | .id')"
if [ -n "$existing" ]; then
  printf '%s' "$ruleset" | gh api --method PUT "repos/cygnet-insights/l4-infrastructure/rulesets/$existing" --input - --silent
else
  printf '%s' "$ruleset" | gh api --method POST repos/cygnet-insights/l4-infrastructure/rulesets --input - --silent
fi
```

The sweep pings each environment's previews check from CI, which reads no secret store, so its URL is an Actions
secret of this repository:

```sh
gh secret set HEARTBEAT_STG_PREVIEWS --repo cygnet-insights/l4-infrastructure --body "$HEARTBEAT_STG_PREVIEWS"
```

## Bringing up `stg`

### The cluster

```sh
tofu -chdir=tofu/envs/stg/cluster init
if tofu -chdir=tofu/envs/stg/cluster state list 2>/dev/null | grep -q 'helm_release\.' &&
  kubectl config get-contexts l4-stg >/dev/null 2>&1 &&
  ! kubectl --context l4-stg get --raw /readyz --request-timeout=15s >/dev/null; then
  echo "the cluster's API doesn't answer through l4-stg: reach it from an address it admits, its credentials brought back, and run this again; a run that can't read it drops its Helm releases from the state" >&2
  false
fi
tofu -chdir=tofu/envs/stg/cluster plan -out setup.tfplan
tofu -chdir=tofu/envs/stg/cluster apply setup.tfplan || { rm -f tofu/envs/stg/cluster/setup.tfplan; false; }
rm -f tofu/envs/stg/cluster/setup.tfplan
tofu -chdir=tofu/envs/stg/cluster state pull | env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" \
  aws s3 cp - s3://l4-offsite/tofu-state/stg/cluster.tfstate --region us-west-2
```

### Its credentials

Your own AWS credentials, which EKS admits as cluster admin since they first applied the cluster root, or since the
cluster root's `admins` names them, as the context `l4-stg`, which every step here names. A removal
run again after one that took the cluster finds none, and goes on; a cluster EKS can't say is gone stops the run:

```sh
if found="$(aws eks describe-cluster --name l4-stg --region us-east-1 2>&1)"; then
  aws eks update-kubeconfig --name l4-stg --region us-east-1 --alias l4-stg
else
  case "$found" in
    *ResourceNotFoundException*) echo "no cluster l4-stg: an earlier removal took it, so there is nothing to reach" ;;
    *) echo "could not tell whether cluster l4-stg stands: $found" >&2; false ;;
  esac
fi
```

### The platform

```sh
tofu -chdir=tofu/envs/stg/platform init
if tofu -chdir=tofu/envs/stg/platform state list 2>/dev/null | grep -q 'helm_release\.' &&
  kubectl config get-contexts l4-stg >/dev/null 2>&1 &&
  ! kubectl --context l4-stg get --raw /readyz --request-timeout=15s >/dev/null; then
  echo "the cluster's API doesn't answer through l4-stg: reach it from an address it admits, its credentials brought back, and run this again; a run that can't read it drops its Helm releases from the state" >&2
  false
fi
tofu -chdir=tofu/envs/stg/platform plan -out setup.tfplan
tofu -chdir=tofu/envs/stg/platform apply setup.tfplan || { rm -f tofu/envs/stg/platform/setup.tfplan; false; }
rm -f tofu/envs/stg/platform/setup.tfplan
tofu -chdir=tofu/envs/stg/platform state pull | env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" \
  aws s3 cp - s3://l4-offsite/tofu-state/stg/platform.tfstate --region us-west-2
```

An apply that stops partway, as a new cluster's first releases can while its API is slow to answer, runs again from
where it stopped: run its block again, or `make apply ENV=stg` (`ROOT=cluster` for the cluster's).

### Argo CD's key and the heartbeats

A read-only deploy key on this repository for the cluster's Argo CD, and the heartbeats' addresses, the registry's read credential,
each written to the cluster's secret store:

```sh
keys="$(mktemp -d)"
ssh-keygen -q -t ed25519 -N '' -C 'argocd l4-stg' -f "$keys/stg"
```

```sh
gh repo deploy-key add "$keys/stg.pub" --repo cygnet-insights/l4-infrastructure --title 'argocd l4-stg'
```

```sh
value="$(jq -n --rawfile key "$keys/stg" '{ssh_private_key: $key}')" && if aws secretsmanager describe-secret --region us-east-1 --secret-id l4-stg/l4/stg/gitops >/dev/null 2>&1; then
  printf '%s' "$value" | aws secretsmanager put-secret-value --region us-east-1 --secret-id l4-stg/l4/stg/gitops --secret-string file:///dev/stdin --output text --query ARN >/dev/null
else
  printf '%s' "$value" | aws secretsmanager create-secret --region us-east-1 --name l4-stg/l4/stg/gitops --secret-string file:///dev/stdin --output text --query ARN >/dev/null
fi
```

```sh
value="$(jq -n '{watchdog: (env.HEARTBEAT_STG_WATCHDOG // error("export HEARTBEAT_STG_WATCHDOG")), backup: (env.HEARTBEAT_STG_BACKUP // error("export HEARTBEAT_STG_BACKUP")), gitops: (env.HEARTBEAT_STG_GITOPS // error("export HEARTBEAT_STG_GITOPS"))}')" && if aws secretsmanager describe-secret --region us-east-1 --secret-id l4-stg/l4/stg/heartbeat >/dev/null 2>&1; then
  printf '%s' "$value" | aws secretsmanager put-secret-value --region us-east-1 --secret-id l4-stg/l4/stg/heartbeat --secret-string file:///dev/stdin --output text --query ARN >/dev/null
else
  printf '%s' "$value" | aws secretsmanager create-secret --region us-east-1 --name l4-stg/l4/stg/heartbeat --secret-string file:///dev/stdin --output text --query ARN >/dev/null
fi
```

```sh
value="$(jq -n --arg server ghcr.io '{server: $server, username: (env.REGISTRY_USERNAME // error("export REGISTRY_USERNAME")), password: (env.REGISTRY_PASSWORD // error("export REGISTRY_PASSWORD"))}')" && if aws secretsmanager describe-secret --region us-east-1 --secret-id l4-stg/l4/stg/registry >/dev/null 2>&1; then
  printf '%s' "$value" | aws secretsmanager put-secret-value --region us-east-1 --secret-id l4-stg/l4/stg/registry --secret-string file:///dev/stdin --output text --query ARN >/dev/null
else
  printf '%s' "$value" | aws secretsmanager create-secret --region us-east-1 --name l4-stg/l4/stg/registry --secret-string file:///dev/stdin --output text --query ARN >/dev/null
fi
```

```sh
rm -r "$keys"
```

### Start GitOps

In `tofu/envs/stg/platform/terraform.tfvars`, set the line its comment shows, and merge it by pull
request:

```hcl
gitops_root = { revision = "main", path = "gitops/envs/stg/root" }
```

### The merge, here

The next apply reads this checkout, so bring the merge into it:

```sh
git pull --ff-only origin main
grep -q '^gitops_root = ' tofu/envs/stg/platform/terraform.tfvars || { echo "gitops_root is not set in tofu/envs/stg/platform/terraform.tfvars on main"; false; }
```

### The platform again

```sh
tofu -chdir=tofu/envs/stg/platform init
if tofu -chdir=tofu/envs/stg/platform state list 2>/dev/null | grep -q 'helm_release\.' &&
  kubectl config get-contexts l4-stg >/dev/null 2>&1 &&
  ! kubectl --context l4-stg get --raw /readyz --request-timeout=15s >/dev/null; then
  echo "the cluster's API doesn't answer through l4-stg: reach it from an address it admits, its credentials brought back, and run this again; a run that can't read it drops its Helm releases from the state" >&2
  false
fi
tofu -chdir=tofu/envs/stg/platform plan -out setup.tfplan
tofu -chdir=tofu/envs/stg/platform apply setup.tfplan || { rm -f tofu/envs/stg/platform/setup.tfplan; false; }
rm -f tofu/envs/stg/platform/setup.tfplan
tofu -chdir=tofu/envs/stg/platform state pull | env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" \
  aws s3 cp - s3://l4-offsite/tofu-state/stg/platform.tfstate --region us-west-2
```

### Everything in step

Each app your CI builds, `app` and `site`, names no image until its first build. Before this wait, run each one's
build from its own repository and merge the pull request it opens here, so its digest is on
`main`, the branch `stg` follows; otherwise the wait ends with an image its
pods can't pull.

Argo CD now runs what `gitops/envs/stg/root/` holds. Wait until every
Application is Synced and Healthy. If one isn't after 30 minutes, the block lists each Application that isn't, with
the conditions Argo CD gives it, such as a path it can't build, and what in it isn't, and every pod with a container
that isn't ready, with its reason, such as an image it can't pull or a node it can't fit on; for a container that
keeps stopping, how it last stopped, the last lines it wrote before then, the first lines naming an error, which an
app retrying a connection writes long before its last, and what its probes last said, since a container the cluster
stops for failing them may have written nothing:

```sh
for attempt in $(seq 60); do
  kubectl --context l4-stg get -n argocd applications.argoproj.io -o json |
    jq -e '(.items | length) > 0 and all(.items[]; .status.sync.status == "Synced" and .status.health.status == "Healthy")' >/dev/null && break
  [ "$attempt" -lt 60 ] || {
    echo "an Application is not Synced and Healthy after 30 minutes:"
    kubectl --context l4-stg get -n argocd applications.argoproj.io -o json |
      jq -r '.items[] | select(.status.sync.status != "Synced" or .status.health.status != "Healthy") | "\(.metadata.name): \(.status.sync.status)/\(.status.health.status) \(.status.operationState.message // "")", (.status.conditions[]? | "  \(.type): \(.message)"), (.status.resources[]? | select((.status // "Synced") != "Synced" or (.health.status // "Healthy") != "Healthy") | "  \(.kind) \(.namespace // "-")/\(.name): \(.status // "-")/\(.health.status // "-") \(.health.message // "")")' || true
    echo "the pods with a container that isn't ready:"
    kubectl --context l4-stg get pods --all-namespaces -o json |
      jq -r '.items[] | select(.status.phase != "Succeeded" and (.status.phase == "Pending" or any(.status.containerStatuses[]?; .ready | not))) | "\(.metadata.namespace)/\(.metadata.name): \(.status.phase) \([.status.containerStatuses[]? | select(.ready | not) | "\(.name) \(.state.waiting.reason // .state.terminated.reason // "not ready") \(.state.waiting.message // "")\(.lastState.terminated | if . then ", last stopped \(.reason) with exit code \(.exitCode)" else "" end)"] | join("; ")) \([.status.conditions[]? | select(.status == "False") | .message // empty] | join("; "))"' || true
    kubectl --context l4-stg get pods --all-namespaces -o json |
      jq -r '.items[] | .metadata as $pod | .status.containerStatuses[]? | select((.ready | not) and .restartCount > 0) | "\($pod.namespace) \($pod.name) \(.name)"' |
      while read -r namespace pod container; do
        echo "the last lines $namespace/$pod's $container wrote before it last stopped:"
        kubectl --context l4-stg logs -n "$namespace" "$pod" -c "$container" --previous --tail=20 || true
        echo "the first lines naming an error in what it wrote then:"
        kubectl --context l4-stg logs -n "$namespace" "$pod" -c "$container" --previous |
          grep -i -E 'error|refused|denied|timed out|timeout|certificate|unreachable|not found|ECONN|ENOTFOUND' | head -n 15 || true
        echo "what $namespace/$pod's probes last said:"
        kubectl --context l4-stg get events -n "$namespace" --field-selector "involvedObject.name=$pod,reason=Unhealthy" -o json |
          jq -r '.items | sort_by(.lastTimestamp) | .[-3:][] | "  \(.message) (\(.count // 1) times)"' || true
      done || true
    false
  }
  sleep 30
done
```

### Check it runs

Each address in the zone answers over HTTPS with a certificate your machine trusts, as soon as its record and
certificate are out, and each operator tool sends a person to the sign-in, as soon as it can reach the sign-in's own new
address. An address outside the zone is named and left out: its DNS is kept elsewhere, and it answers only once that DNS
points it here, since its certificate is proven over plain HTTP through that name alone. A resolver that looked the name
up before then goes on saying it doesn't exist for as long as that DNS tells it to, often half an hour or more:

```sh
zone="$(setting tofu/envs/stg/cluster zone)"
hosts="app.stg.l4.example.com site.stg.l4.example.com"
tools=""
for host in $hosts; do
  case "$host" in
    "$zone" | *".$zone") ;;
    *) echo "https://$host/ is outside $zone, so it answers once its own DNS points it here"; continue ;;
  esac
  for attempt in $(seq 40); do
    curl -sS -o /dev/null --max-time 15 "https://$host/" && break
    [ "$attempt" -lt 40 ] || { echo "https://$host/ does not answer over HTTPS after 10 minutes"; false; }
    sleep 15
  done
done
for tool in $tools; do
  for attempt in $(seq 40); do
    [ -n "$(curl -sS -o /dev/null --max-time 15 -w '%{redirect_url}' "https://${tool%%:*}.$zone${tool#*:}" || true)" ] && break
    [ "$attempt" -lt 40 ] || { echo "${tool%%:*}.$zone sends no one to the sign-in after 10 minutes"; false; }
    sleep 15
  done
done
```

### Your resources

Where `stg`'s parts are: its addresses, then their pages in your provider's console, printed as a
list and changing nothing. `make resources ENV=stg` writes the same list into `README.md`'s "Your
resources", between `stg`'s two lines, replacing what was there; commit it, and keep lines of your
own outside those two lines:

```sh
setting() {
  local value
  value="$(sed -n "s/^$2[[:space:]]*=[[:space:]]*//p" "$1/terraform.tfvars" 2>/dev/null | tail -n 1 | sed -e 's/[[:space:]]*#.*$//' -e 's/^"\(.*\)"$/\1/')"
  printf '%s' "${value:-$(printenv "TF_VAR_$2")}"
}
zone="$(setting tofu/envs/stg/cluster zone)"
hosts="app.stg.l4.example.com site.stg.l4.example.com"
printf '### `%s`\n\n' stg
for host in $hosts; do
  echo "- https://$host"
done
echo "- The cluster l4-stg in AWS's console: https://us-east-1.console.aws.amazon.com/eks/home?region=us-east-1#/clusters/l4-stg"
echo "- Its load balancers: https://us-east-1.console.aws.amazon.com/ec2/home?region=us-east-1#LoadBalancers:"
echo "- Its logs: https://us-east-1.console.aws.amazon.com/cloudwatch/home?region=us-east-1#logsV2:log-groups"
echo "- The state's bucket: https://s3.console.aws.amazon.com/s3/buckets/l4-tofu-state?region=us-west-2"
echo "- The off-site bucket: https://s3.console.aws.amazon.com/s3/buckets/l4-offsite?region=us-west-2"
echo "- Billing: https://us-east-1.console.aws.amazon.com/billing/home#/"
echo "- Its DNS records in Route 53, in the hosted zone holding $zone: https://us-east-1.console.aws.amazon.com/route53/v2/hostedzones"
echo "- Its secrets in Secrets Manager: https://us-east-1.console.aws.amazon.com/secretsmanager/listsecrets?region=us-east-1"
```

## Bringing up `prod`

### The cluster

```sh
tofu -chdir=tofu/envs/prod/cluster init
if tofu -chdir=tofu/envs/prod/cluster state list 2>/dev/null | grep -q 'helm_release\.' &&
  kubectl config get-contexts l4-prod >/dev/null 2>&1 &&
  ! kubectl --context l4-prod get --raw /readyz --request-timeout=15s >/dev/null; then
  echo "the cluster's API doesn't answer through l4-prod: reach it from an address it admits, its credentials brought back, and run this again; a run that can't read it drops its Helm releases from the state" >&2
  false
fi
tofu -chdir=tofu/envs/prod/cluster plan -out setup.tfplan
tofu -chdir=tofu/envs/prod/cluster apply setup.tfplan || { rm -f tofu/envs/prod/cluster/setup.tfplan; false; }
rm -f tofu/envs/prod/cluster/setup.tfplan
tofu -chdir=tofu/envs/prod/cluster state pull | env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" \
  aws s3 cp - s3://l4-offsite/tofu-state/prod/cluster.tfstate --region us-west-2
```

### Its credentials

Your own AWS credentials, which EKS admits as cluster admin since they first applied the cluster root, or since the
cluster root's `admins` names them, as the context `l4-prod`, which every step here names. A removal
run again after one that took the cluster finds none, and goes on; a cluster EKS can't say is gone stops the run:

```sh
if found="$(aws eks describe-cluster --name l4-prod --region us-east-1 2>&1)"; then
  aws eks update-kubeconfig --name l4-prod --region us-east-1 --alias l4-prod
else
  case "$found" in
    *ResourceNotFoundException*) echo "no cluster l4-prod: an earlier removal took it, so there is nothing to reach" ;;
    *) echo "could not tell whether cluster l4-prod stands: $found" >&2; false ;;
  esac
fi
```

### The platform

```sh
tofu -chdir=tofu/envs/prod/platform init
if tofu -chdir=tofu/envs/prod/platform state list 2>/dev/null | grep -q 'helm_release\.' &&
  kubectl config get-contexts l4-prod >/dev/null 2>&1 &&
  ! kubectl --context l4-prod get --raw /readyz --request-timeout=15s >/dev/null; then
  echo "the cluster's API doesn't answer through l4-prod: reach it from an address it admits, its credentials brought back, and run this again; a run that can't read it drops its Helm releases from the state" >&2
  false
fi
tofu -chdir=tofu/envs/prod/platform plan -out setup.tfplan
tofu -chdir=tofu/envs/prod/platform apply setup.tfplan || { rm -f tofu/envs/prod/platform/setup.tfplan; false; }
rm -f tofu/envs/prod/platform/setup.tfplan
tofu -chdir=tofu/envs/prod/platform state pull | env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" \
  aws s3 cp - s3://l4-offsite/tofu-state/prod/platform.tfstate --region us-west-2
```

An apply that stops partway, as a new cluster's first releases can while its API is slow to answer, runs again from
where it stopped: run its block again, or `make apply ENV=prod` (`ROOT=cluster` for the cluster's).

### Argo CD's key and the heartbeats

A read-only deploy key on this repository for the cluster's Argo CD, and the heartbeats' addresses, the registry's read credential,
each written to the cluster's secret store:

```sh
keys="$(mktemp -d)"
ssh-keygen -q -t ed25519 -N '' -C 'argocd l4-prod' -f "$keys/prod"
```

```sh
gh repo deploy-key add "$keys/prod.pub" --repo cygnet-insights/l4-infrastructure --title 'argocd l4-prod'
```

```sh
value="$(jq -n --rawfile key "$keys/prod" '{ssh_private_key: $key}')" && if aws secretsmanager describe-secret --region us-east-1 --secret-id l4-prod/l4/prod/gitops >/dev/null 2>&1; then
  printf '%s' "$value" | aws secretsmanager put-secret-value --region us-east-1 --secret-id l4-prod/l4/prod/gitops --secret-string file:///dev/stdin --output text --query ARN >/dev/null
else
  printf '%s' "$value" | aws secretsmanager create-secret --region us-east-1 --name l4-prod/l4/prod/gitops --secret-string file:///dev/stdin --output text --query ARN >/dev/null
fi
```

```sh
value="$(jq -n '{watchdog: (env.HEARTBEAT_PROD_WATCHDOG // error("export HEARTBEAT_PROD_WATCHDOG")), backup: (env.HEARTBEAT_PROD_BACKUP // error("export HEARTBEAT_PROD_BACKUP")), gitops: (env.HEARTBEAT_PROD_GITOPS // error("export HEARTBEAT_PROD_GITOPS"))}')" && if aws secretsmanager describe-secret --region us-east-1 --secret-id l4-prod/l4/prod/heartbeat >/dev/null 2>&1; then
  printf '%s' "$value" | aws secretsmanager put-secret-value --region us-east-1 --secret-id l4-prod/l4/prod/heartbeat --secret-string file:///dev/stdin --output text --query ARN >/dev/null
else
  printf '%s' "$value" | aws secretsmanager create-secret --region us-east-1 --name l4-prod/l4/prod/heartbeat --secret-string file:///dev/stdin --output text --query ARN >/dev/null
fi
```

```sh
value="$(jq -n --arg server ghcr.io '{server: $server, username: (env.REGISTRY_USERNAME // error("export REGISTRY_USERNAME")), password: (env.REGISTRY_PASSWORD // error("export REGISTRY_PASSWORD"))}')" && if aws secretsmanager describe-secret --region us-east-1 --secret-id l4-prod/l4/prod/registry >/dev/null 2>&1; then
  printf '%s' "$value" | aws secretsmanager put-secret-value --region us-east-1 --secret-id l4-prod/l4/prod/registry --secret-string file:///dev/stdin --output text --query ARN >/dev/null
else
  printf '%s' "$value" | aws secretsmanager create-secret --region us-east-1 --name l4-prod/l4/prod/registry --secret-string file:///dev/stdin --output text --query ARN >/dev/null
fi
```

```sh
rm -r "$keys"
```

### Start GitOps

In `tofu/envs/prod/platform/terraform.tfvars`, set the line its comment shows, and merge it by pull
request:

```hcl
gitops_root = { revision = "prod", path = "gitops/envs/prod/root" }
```

### The merge, here

The next apply reads this checkout, so bring the merge into it:

```sh
git pull --ff-only origin main
grep -q '^gitops_root = ' tofu/envs/prod/platform/terraform.tfvars || { echo "gitops_root is not set in tofu/envs/prod/platform/terraform.tfvars on main"; false; }
```

### The platform again

```sh
tofu -chdir=tofu/envs/prod/platform init
if tofu -chdir=tofu/envs/prod/platform state list 2>/dev/null | grep -q 'helm_release\.' &&
  kubectl config get-contexts l4-prod >/dev/null 2>&1 &&
  ! kubectl --context l4-prod get --raw /readyz --request-timeout=15s >/dev/null; then
  echo "the cluster's API doesn't answer through l4-prod: reach it from an address it admits, its credentials brought back, and run this again; a run that can't read it drops its Helm releases from the state" >&2
  false
fi
tofu -chdir=tofu/envs/prod/platform plan -out setup.tfplan
tofu -chdir=tofu/envs/prod/platform apply setup.tfplan || { rm -f tofu/envs/prod/platform/setup.tfplan; false; }
rm -f tofu/envs/prod/platform/setup.tfplan
tofu -chdir=tofu/envs/prod/platform state pull | env -u AWS_PROFILE -u AWS_SESSION_TOKEN AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" \
  aws s3 cp - s3://l4-offsite/tofu-state/prod/platform.tfstate --region us-west-2
```

### Everything in step

Each app your CI builds, `app` and `site`, names no image until its first build. Before this wait, run each one's
build from its own repository and merge the pull request it opens here, so its digest is on
`prod`, the branch `prod` follows; otherwise the wait ends with an image its
pods can't pull.

Argo CD now runs what `gitops/envs/prod/root/` holds. Wait until every
Application is Synced and Healthy. If one isn't after 30 minutes, the block lists each Application that isn't, with
the conditions Argo CD gives it, such as a path it can't build, and what in it isn't, and every pod with a container
that isn't ready, with its reason, such as an image it can't pull or a node it can't fit on; for a container that
keeps stopping, how it last stopped, the last lines it wrote before then, the first lines naming an error, which an
app retrying a connection writes long before its last, and what its probes last said, since a container the cluster
stops for failing them may have written nothing:

```sh
for attempt in $(seq 60); do
  kubectl --context l4-prod get -n argocd applications.argoproj.io -o json |
    jq -e '(.items | length) > 0 and all(.items[]; .status.sync.status == "Synced" and .status.health.status == "Healthy")' >/dev/null && break
  [ "$attempt" -lt 60 ] || {
    echo "an Application is not Synced and Healthy after 30 minutes:"
    kubectl --context l4-prod get -n argocd applications.argoproj.io -o json |
      jq -r '.items[] | select(.status.sync.status != "Synced" or .status.health.status != "Healthy") | "\(.metadata.name): \(.status.sync.status)/\(.status.health.status) \(.status.operationState.message // "")", (.status.conditions[]? | "  \(.type): \(.message)"), (.status.resources[]? | select((.status // "Synced") != "Synced" or (.health.status // "Healthy") != "Healthy") | "  \(.kind) \(.namespace // "-")/\(.name): \(.status // "-")/\(.health.status // "-") \(.health.message // "")")' || true
    echo "the pods with a container that isn't ready:"
    kubectl --context l4-prod get pods --all-namespaces -o json |
      jq -r '.items[] | select(.status.phase != "Succeeded" and (.status.phase == "Pending" or any(.status.containerStatuses[]?; .ready | not))) | "\(.metadata.namespace)/\(.metadata.name): \(.status.phase) \([.status.containerStatuses[]? | select(.ready | not) | "\(.name) \(.state.waiting.reason // .state.terminated.reason // "not ready") \(.state.waiting.message // "")\(.lastState.terminated | if . then ", last stopped \(.reason) with exit code \(.exitCode)" else "" end)"] | join("; ")) \([.status.conditions[]? | select(.status == "False") | .message // empty] | join("; "))"' || true
    kubectl --context l4-prod get pods --all-namespaces -o json |
      jq -r '.items[] | .metadata as $pod | .status.containerStatuses[]? | select((.ready | not) and .restartCount > 0) | "\($pod.namespace) \($pod.name) \(.name)"' |
      while read -r namespace pod container; do
        echo "the last lines $namespace/$pod's $container wrote before it last stopped:"
        kubectl --context l4-prod logs -n "$namespace" "$pod" -c "$container" --previous --tail=20 || true
        echo "the first lines naming an error in what it wrote then:"
        kubectl --context l4-prod logs -n "$namespace" "$pod" -c "$container" --previous |
          grep -i -E 'error|refused|denied|timed out|timeout|certificate|unreachable|not found|ECONN|ENOTFOUND' | head -n 15 || true
        echo "what $namespace/$pod's probes last said:"
        kubectl --context l4-prod get events -n "$namespace" --field-selector "involvedObject.name=$pod,reason=Unhealthy" -o json |
          jq -r '.items | sort_by(.lastTimestamp) | .[-3:][] | "  \(.message) (\(.count // 1) times)"' || true
      done || true
    false
  }
  sleep 30
done
```

### Check it runs

Each address in the zone answers over HTTPS with a certificate your machine trusts, as soon as its record and
certificate are out, and each operator tool sends a person to the sign-in, as soon as it can reach the sign-in's own new
address. An address outside the zone is named and left out: its DNS is kept elsewhere, and it answers only once that DNS
points it here, since its certificate is proven over plain HTTP through that name alone. A resolver that looked the name
up before then goes on saying it doesn't exist for as long as that DNS tells it to, often half an hour or more:

```sh
zone="$(setting tofu/envs/prod/cluster zone)"
hosts="app.l4.example.com site.l4.example.com"
tools=""
for host in $hosts; do
  case "$host" in
    "$zone" | *".$zone") ;;
    *) echo "https://$host/ is outside $zone, so it answers once its own DNS points it here"; continue ;;
  esac
  for attempt in $(seq 40); do
    curl -sS -o /dev/null --max-time 15 "https://$host/" && break
    [ "$attempt" -lt 40 ] || { echo "https://$host/ does not answer over HTTPS after 10 minutes"; false; }
    sleep 15
  done
done
for tool in $tools; do
  for attempt in $(seq 40); do
    [ -n "$(curl -sS -o /dev/null --max-time 15 -w '%{redirect_url}' "https://${tool%%:*}.$zone${tool#*:}" || true)" ] && break
    [ "$attempt" -lt 40 ] || { echo "${tool%%:*}.$zone sends no one to the sign-in after 10 minutes"; false; }
    sleep 15
  done
done
```

### Your resources

Where `prod`'s parts are: its addresses, then their pages in your provider's console, printed as a
list and changing nothing. `make resources ENV=prod` writes the same list into `README.md`'s "Your
resources", between `prod`'s two lines, replacing what was there; commit it, and keep lines of your
own outside those two lines:

```sh
setting() {
  local value
  value="$(sed -n "s/^$2[[:space:]]*=[[:space:]]*//p" "$1/terraform.tfvars" 2>/dev/null | tail -n 1 | sed -e 's/[[:space:]]*#.*$//' -e 's/^"\(.*\)"$/\1/')"
  printf '%s' "${value:-$(printenv "TF_VAR_$2")}"
}
zone="$(setting tofu/envs/prod/cluster zone)"
hosts="app.l4.example.com site.l4.example.com"
printf '### `%s`\n\n' prod
for host in $hosts; do
  echo "- https://$host"
done
echo "- The cluster l4-prod in AWS's console: https://us-east-1.console.aws.amazon.com/eks/home?region=us-east-1#/clusters/l4-prod"
echo "- Its load balancers: https://us-east-1.console.aws.amazon.com/ec2/home?region=us-east-1#LoadBalancers:"
echo "- Its logs: https://us-east-1.console.aws.amazon.com/cloudwatch/home?region=us-east-1#logsV2:log-groups"
echo "- The state's bucket: https://s3.console.aws.amazon.com/s3/buckets/l4-tofu-state?region=us-west-2"
echo "- The off-site bucket: https://s3.console.aws.amazon.com/s3/buckets/l4-offsite?region=us-west-2"
echo "- Billing: https://us-east-1.console.aws.amazon.com/billing/home#/"
echo "- Its DNS records in Route 53, in the hosted zone holding $zone: https://us-east-1.console.aws.amazon.com/route53/v2/hostedzones"
echo "- Its secrets in Secrets Manager: https://us-east-1.console.aws.amazon.com/secretsmanager/listsecrets?region=us-east-1"
```

## In a later session

A new shell knows only `terraform.tfvars`. Before any later apply, and before a removal, bring back the rest:

### Signing in

The tools: `aws`, `tofu`, `kubectl`, `gh`, `jq` and `ssh-keygen`, with `gh` signed in to GitHub as someone who may
add deploy keys to this repository.

Sign in to AWS as yourself, in l4's account, with rights to make the clusters and their buckets: export
your profile as `AWS_PROFILE`, after `aws sso login` where it signs in through IAM Identity Center. The commands here
and OpenTofu read the same credentials, the state's bucket among what they reach.

### The secrets you export again

`terraform.tfvars` still holds the values. Export again each secret "The secrets you export" lists, apart from the
heartbeats' addresses and the apps' own secrets, which only the bring-up writes.

### `stg`'s credentials

Your own AWS credentials, which EKS admits as cluster admin since they first applied the cluster root, or since the
cluster root's `admins` names them, as the context `l4-stg`, which every step here names. A removal
run again after one that took the cluster finds none, and goes on; a cluster EKS can't say is gone stops the run:

```sh
if found="$(aws eks describe-cluster --name l4-stg --region us-east-1 2>&1)"; then
  aws eks update-kubeconfig --name l4-stg --region us-east-1 --alias l4-stg
else
  case "$found" in
    *ResourceNotFoundException*) echo "no cluster l4-stg: an earlier removal took it, so there is nothing to reach" ;;
    *) echo "could not tell whether cluster l4-stg stands: $found" >&2; false ;;
  esac
fi
```

### `prod`'s credentials

Your own AWS credentials, which EKS admits as cluster admin since they first applied the cluster root, or since the
cluster root's `admins` names them, as the context `l4-prod`, which every step here names. A removal
run again after one that took the cluster finds none, and goes on; a cluster EKS can't say is gone stops the run:

```sh
if found="$(aws eks describe-cluster --name l4-prod --region us-east-1 2>&1)"; then
  aws eks update-kubeconfig --name l4-prod --region us-east-1 --alias l4-prod
else
  case "$found" in
    *ResourceNotFoundException*) echo "no cluster l4-prod: an earlier removal took it, so there is nothing to reach" ;;
    *) echo "could not tell whether cluster l4-prod stands: $found" >&2; false ;;
  esac
fi
```

### The off-site key

The key the backups write with, which each environment's platform keeps in its cluster's secret store, read back from
the first that holds it, unless you exported one yourself, and tested before it is used. A bring-up, which sets
`OFFSITE_NEW` to `yes`, that finds no working key, as after one that stopped before the platform, makes one beside any
the off-site user holds, never removing one, so a key another environment's backups write with keeps working; the next
apply of each platform root hands the platform the new one. Only `make rotate-offsite`, which sets `OFFSITE_ROTATE` to
`yes`, removes keys: it replaces every key with a new one, and each environment's platform root then needs an apply.

```sh
offsite_unread=""
if [ -z "${TF_VAR_offsite_access_key:-}" ]; then
  if found="$(aws secretsmanager get-secret-value --region us-east-1 --secret-id l4-prod/l4/prod/offsite --output json 2>&1)"; then
    stored="$(jq -r '(.SecretString // (.SecretBinary | @base64d)) | fromjson? | select(.access_key and .secret_key) | "\(.access_key) \(.secret_key)"' <<<"$found")"
    [ -z "$stored" ] || read -r TF_VAR_offsite_access_key TF_VAR_offsite_secret_key <<<"$stored"
  else
    case "$found" in *ResourceNotFoundException*) ;; *) offsite_unread="$offsite_unread l4-prod/l4/prod/offsite" ;; esac
  fi
fi
if [ -z "${TF_VAR_offsite_access_key:-}" ]; then
  if found="$(aws secretsmanager get-secret-value --region us-east-1 --secret-id l4-stg/l4/stg/offsite --output json 2>&1)"; then
    stored="$(jq -r '(.SecretString // (.SecretBinary | @base64d)) | fromjson? | select(.access_key and .secret_key) | "\(.access_key) \(.secret_key)"' <<<"$found")"
    [ -z "$stored" ] || read -r TF_VAR_offsite_access_key TF_VAR_offsite_secret_key <<<"$stored"
  else
    case "$found" in *ResourceNotFoundException*) ;; *) offsite_unread="$offsite_unread l4-stg/l4/stg/offsite" ;; esac
  fi
fi
export TF_VAR_offsite_access_key TF_VAR_offsite_secret_key
```

```sh
[ -z "$offsite_unread" ] || echo "the off-site key could not be read from:$offsite_unread" >&2
if [ -n "${TF_VAR_offsite_access_key:-}" ] && ! env -u AWS_PROFILE AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" aws sts get-caller-identity >/dev/null 2>&1; then
  echo "the off-site key read back no longer works: make rotate-offsite replaces it" >&2
  unset TF_VAR_offsite_access_key TF_VAR_offsite_secret_key
fi
if [ "${OFFSITE_ROTATE:-}" = yes ]; then
  for key in $(aws iam list-access-keys --user-name l4-offsite --query 'AccessKeyMetadata[].AccessKeyId' --output text); do
    aws iam delete-access-key --user-name l4-offsite --access-key-id "$key"
  done
  read -r TF_VAR_offsite_access_key TF_VAR_offsite_secret_key < <(aws iam create-access-key --user-name l4-offsite --query 'AccessKey.[AccessKeyId, SecretAccessKey]' --output text)
elif [ -z "${TF_VAR_offsite_access_key:-}" ] && [ "${OFFSITE_NEW:-}" = yes ]; then
  held="$(aws iam list-access-keys --user-name l4-offsite --query 'AccessKeyMetadata[].AccessKeyId' --output text | wc -w | tr -d ' ')"
  [ "$held" -lt 2 ] || { echo "no store holds a working off-site key and its user holds two already: make rotate-offsite replaces them" >&2; false; }
  read -r TF_VAR_offsite_access_key TF_VAR_offsite_secret_key < <(aws iam create-access-key --user-name l4-offsite --query 'AccessKey.[AccessKeyId, SecretAccessKey]' --output text)
fi
if [ -n "${TF_VAR_offsite_access_key:-}" ]; then
  export TF_VAR_offsite_access_key TF_VAR_offsite_secret_key
else
  echo "no working off-site key here: make later reads it once this shell has every cluster's credentials, make up makes one where none exists" >&2
fi
```

### Check everything again

`ENV`, which `make` sets, names the environment whose branch this checkout must be at; without it, any environment's
branch will do.

```sh
missing=""
check() { eval "$2" >/dev/null 2>&1 || missing="$missing- $1"$'\n'; }
setting() {
  local value
  value="$(sed -n "s/^$2[[:space:]]*=[[:space:]]*//p" "$1/terraform.tfvars" 2>/dev/null | tail -n 1 | sed -e 's/[[:space:]]*#.*$//' -e 's/^"\(.*\)"$/\1/')"
  printf '%s' "${value:-$(printenv "TF_VAR_$2")}"
}
newer() {
  awk -v floor="$1" -v found="$2" 'BEGIN {
    split(floor, a, "."); split(found, b, ".")
    for (i = 1; i <= 3; i++) { if (b[i] + 0 > a[i] + 0) exit 0; if (b[i] + 0 < a[i] + 0) exit 1 }
    exit 0 }'
}
check "run these blocks in bash, not another shell" '[ -n "${BASH_VERSION:-}" ]'
for tool in git curl jq ssh-keygen kubectl tofu; do
  check "install $tool" "command -v $tool"
done
check "install OpenTofu 1.12 or newer" 'newer 1.12 "$(tofu version -json | jq -r .terraform_version)"'
check "set zone in tofu/envs/stg/cluster/terraform.tfvars, or export TF_VAR_zone" '[ -n "$(setting tofu/envs/stg/cluster zone)" ]'
check "set admin_cidrs in tofu/envs/stg/cluster/terraform.tfvars, or export TF_VAR_admin_cidrs" '[ -n "$(setting tofu/envs/stg/cluster admin_cidrs)" ]'
check "set acme_email in tofu/envs/stg/platform/terraform.tfvars, or export TF_VAR_acme_email" '[ -n "$(setting tofu/envs/stg/platform acme_email)" ]'
check "set github_client_id in tofu/envs/stg/platform/terraform.tfvars, or export TF_VAR_github_client_id" '[ -n "$(setting tofu/envs/stg/platform github_client_id)" ]'
check "set zone in tofu/envs/prod/cluster/terraform.tfvars, or export TF_VAR_zone" '[ -n "$(setting tofu/envs/prod/cluster zone)" ]'
check "set admin_cidrs in tofu/envs/prod/cluster/terraform.tfvars, or export TF_VAR_admin_cidrs" '[ -n "$(setting tofu/envs/prod/cluster admin_cidrs)" ]'
check "set budget_emails in tofu/envs/prod/cluster/terraform.tfvars, or export TF_VAR_budget_emails" '[ -n "$(setting tofu/envs/prod/cluster budget_emails)" ]'
check "set acme_email in tofu/envs/prod/platform/terraform.tfvars, or export TF_VAR_acme_email" '[ -n "$(setting tofu/envs/prod/platform acme_email)" ]'
check "set github_client_id in tofu/envs/prod/platform/terraform.tfvars, or export TF_VAR_github_client_id" '[ -n "$(setting tofu/envs/prod/platform github_client_id)" ]'
check "export TF_VAR_github_client_secret" '[ -n "$(printenv TF_VAR_github_client_secret)" ]'
origin="$(git remote get-url origin 2>/dev/null | sed -e 's#^[a-z+]*://##' -e 's#^[^@/]*@##' -e 's#:#/#' -e 's#^ssh\.\([^/]*\)/v3/#\1/#' -e 's#/_git/#/#' -e 's#\.git$##' | tr '[:upper:]' '[:lower:]' || true)"
check "make this checkout's origin github.com/cygnet-insights/l4-infrastructure, the repository Argo CD reads, not ${origin:-nothing}: git remote add origin git@github.com:cygnet-insights/l4-infrastructure.git" '[ "$origin" = "github.com/cygnet-insights/l4-infrastructure" ]'
followed() {
  case "${ENV:-}" in
    stg) echo main ;;
    prod) echo prod ;;
    *) echo main prod ;;
  esac
}
current() {
  local branch head
  head="$(git rev-parse -q --verify HEAD)" || return 1
  for branch in $(followed); do
    [ "$(git ls-remote origin "refs/heads/$branch" | cut -f1)" = "$head" ] && return 0
  done
  return 1
}
check "check out $(followed | sed 's/ / or /g'), the branch ${ENV:-each environment} follows, at origin's commit: git switch to it, then push or pull" current
check "push the branch prod to origin: git push origin main:prod" 'git ls-remote --exit-code origin refs/heads/prod'
```

```sh
check "install the AWS CLI: https://aws.amazon.com/cli/" 'command -v aws'
check "sign in to AWS: export AWS_PROFILE, after aws sso login where it signs in through IAM Identity Center" 'aws sts get-caller-identity'
quota() { { aws service-quotas get-service-quota --region "$1" --service-code "$2" --quota-code "$3" --query 'Quota.Value' --output text 2>/dev/null || true; } | cut -d. -f1 | grep -x '[0-9][0-9]*' || true; }
cpus() { { aws ec2 describe-instance-types --region "$1" --instance-types "$2" --query 'InstanceTypes[0].VCpuInfo.DefaultVCpus' --output text 2>/dev/null || true; } | grep -x '[0-9][0-9]*' || true; }
running() {
  { aws ec2 describe-instances --region "$1" --filters Name=instance-state-name,Values=pending,running --output text \
    --query 'Reservations[].Instances[].[InstanceType, CpuOptions.CoreCount, CpuOptions.ThreadsPerCore]' 2>/dev/null || true; } |
    awk '$1 ~ /^[acdhimrtz]/ { sum += $2 * $3 } END { print sum + 0 }'
}
counted() { { aws ec2 "$@" --output text 2>/dev/null || true; } | grep -x '[0-9][0-9]*' || true; }
region="us-east-1"
standing="$(counted describe-vpcs --region "$region" --filters Name=tag:Name,Values=l4-stg --query 'length(Vpcs)')"
if [ "${standing:-0}" -eq 0 ]; then
  per="$(cpus "$region" t3a.large)"
  need=$(( 2 * ${per:-0} ))
  limit="$(quota "$region" ec2 L-1216C47A)"
  free=$(( ${limit:-0} - $(running "$region") ))
  check "make room for stg's $need vCPUs of on-demand standard instances in $region, where ${free} of the account's quota are free: ask AWS for more in the Service Quotas console (Running On-Demand Standard instances), or stop what runs there" '[ -n "$per" ] && [ -n "$limit" ] && [ "$free" -ge "$need" ]'
  vpcs="$(counted describe-vpcs --region "$region" --query 'length(Vpcs)')"
  vpc_limit="$(quota "$region" vpc L-F678F1CE)"
  check "make room for stg's VPC in $region, which holds ${vpcs:-an unknown number} of the ${vpc_limit:-unknown number} its quota allows: remove one, or ask AWS for more in the Service Quotas console (VPCs per Region)" '[ -n "$vpcs" ] && [ -n "$vpc_limit" ] && [ "$vpcs" -lt "$vpc_limit" ]'
  size="small"
  case "$size" in standard) nat=3 ;; *) nat=1 ;; esac
  addresses="$(counted describe-addresses --region "$region" --query 'length(Addresses)')"
  address_limit="$(quota "$region" ec2 L-0263D0A3)"
  check "make room for stg's $nat NAT gateways' addresses in $region, which holds ${addresses:-an unknown number} of the ${address_limit:-unknown number} Elastic IPs its quota allows: release one, or ask AWS for more in the Service Quotas console (EC2-VPC Elastic IPs)" '[ -n "$addresses" ] && [ -n "$address_limit" ] && [ $(( addresses + nat )) -le "$address_limit" ]'
fi
gpu_limit="$(quota "$region" ec2 L-DB2E81BA)"
check "ask AWS for GPU instances in $region, for stg's 0 accelerated nodes: the Service Quotas console's Running On-Demand G and VT instances, which allows ${gpu_limit:-no} vCPUs" '[ 0 -eq 0 ] || [ "${gpu_limit:-0}" -gt 0 ]'
region="us-east-1"
standing="$(counted describe-vpcs --region "$region" --filters Name=tag:Name,Values=l4-prod --query 'length(Vpcs)')"
if [ "${standing:-0}" -eq 0 ]; then
  per="$(cpus "$region" t3a.large)"
  need=$(( 2 * ${per:-0} ))
  limit="$(quota "$region" ec2 L-1216C47A)"
  free=$(( ${limit:-0} - $(running "$region") ))
  check "make room for prod's $need vCPUs of on-demand standard instances in $region, where ${free} of the account's quota are free: ask AWS for more in the Service Quotas console (Running On-Demand Standard instances), or stop what runs there" '[ -n "$per" ] && [ -n "$limit" ] && [ "$free" -ge "$need" ]'
  vpcs="$(counted describe-vpcs --region "$region" --query 'length(Vpcs)')"
  vpc_limit="$(quota "$region" vpc L-F678F1CE)"
  check "make room for prod's VPC in $region, which holds ${vpcs:-an unknown number} of the ${vpc_limit:-unknown number} its quota allows: remove one, or ask AWS for more in the Service Quotas console (VPCs per Region)" '[ -n "$vpcs" ] && [ -n "$vpc_limit" ] && [ "$vpcs" -lt "$vpc_limit" ]'
  size="small"
  case "$size" in standard) nat=3 ;; *) nat=1 ;; esac
  addresses="$(counted describe-addresses --region "$region" --query 'length(Addresses)')"
  address_limit="$(quota "$region" ec2 L-0263D0A3)"
  check "make room for prod's $nat NAT gateways' addresses in $region, which holds ${addresses:-an unknown number} of the ${address_limit:-unknown number} Elastic IPs its quota allows: release one, or ask AWS for more in the Service Quotas console (EC2-VPC Elastic IPs)" '[ -n "$addresses" ] && [ -n "$address_limit" ] && [ $(( addresses + nat )) -le "$address_limit" ]'
fi
gpu_limit="$(quota "$region" ec2 L-DB2E81BA)"
check "ask AWS for GPU instances in $region, for prod's 0 accelerated nodes: the Service Quotas console's Running On-Demand G and VT instances, which allows ${gpu_limit:-no} vCPUs" '[ 0 -eq 0 ] || [ "${gpu_limit:-0}" -gt 0 ]'
```

```sh
hosted() { aws route53 list-hosted-zones-by-name --dns-name "$1." --max-items 1 --output json 2>/dev/null | jq -r --arg name "$1." '.HostedZones[] | select(.Name == $name and (.Config.PrivateZone | not)) | .Id' || true; }
published() { [ -n "$1" ] && aws route53 list-resource-record-sets --hosted-zone-id "$1" --start-record-name "$2." --max-items 1 --output json | jq -e --arg name "$2." 'any(.ResourceRecordSets[]; .Name == $name)' >/dev/null; }
zone="$(setting tofu/envs/stg/cluster zone)"
check "make a public Route 53 hosted zone for ${zone:-the zone} in this account, delegated from its parent" '[ -n "$(hosted "$zone")" ]'
zone="$(setting tofu/envs/prod/cluster zone)"
check "make a public Route 53 hosted zone for ${zone:-the zone} in this account, delegated from its parent" '[ -n "$(hosted "$zone")" ]'
```

```sh
client="$(setting tofu/envs/stg/platform github_client_id)"
check "give github_client_id in tofu/envs/stg/platform, ${client:-not set yet}, and TF_VAR_github_client_secret from one GitHub OAuth app: GitHub does not know that pair" '[ -n "$client" ] && [ "$(printf "%s:%s" "$client" "$(printenv TF_VAR_github_client_secret)" | base64 | tr -d "\n" | sed "s/^/Authorization: Basic /" | curl -sS -o /dev/null --max-time 20 -w "%{http_code}" -H @- -H "Accept: application/vnd.github+json" -X POST "https://api.github.com/applications/$client/token" -d "{\"access_token\": \"none\"}")" = 404 ]'
client="$(setting tofu/envs/prod/platform github_client_id)"
check "give github_client_id in tofu/envs/prod/platform, ${client:-not set yet}, and TF_VAR_github_client_secret from one GitHub OAuth app: GitHub does not know that pair" '[ -n "$client" ] && [ "$(printf "%s:%s" "$client" "$(printenv TF_VAR_github_client_secret)" | base64 | tr -d "\n" | sed "s/^/Authorization: Basic /" | curl -sS -o /dev/null --max-time 20 -w "%{http_code}" -H @- -H "Accept: application/vnd.github+json" -X POST "https://api.github.com/applications/$client/token" -d "{\"access_token\": \"none\"}")" = 404 ]'
```

```sh
held="$(aws secretsmanager list-secrets --region us-east-1 --include-planned-deletion --filters Key=name,Values=l4-stg/ --query 'SecretList[?DeletedDate].Name' --output text 2>/dev/null | tr '\t' ' ' || true)"
check "free the names a deletion still holds under l4-stg/, ${held}: restore each in the Secrets Manager console, or delete each at once, aws secretsmanager delete-secret --region us-east-1 --force-delete-without-recovery --secret-id with its name" '[ -z "$held" ]'
held="$(aws secretsmanager list-secrets --region us-east-1 --include-planned-deletion --filters Key=name,Values=l4-prod/ --query 'SecretList[?DeletedDate].Name' --output text 2>/dev/null | tr '\t' ' ' || true)"
check "free the names a deletion still holds under l4-prod/, ${held}: restore each in the Secrets Manager console, or delete each at once, aws secretsmanager delete-secret --region us-east-1 --force-delete-without-recovery --secret-id with its name" '[ -z "$held" ]'
```

```sh
check "install gh, GitHub's command line: https://cli.github.com" 'command -v gh'
check "sign gh in to GitHub: gh auth login" 'gh auth status'
check "create cygnet-insights/l4-infrastructure on GitHub, and sign gh in as someone who administers it, which adding a deploy key needs" 'gh api repos/cygnet-insights/l4-infrastructure/keys --silent'
check "set DELIVERY_APP_ID, the delivery app's id, as a variable of cygnet-insights/l4-infrastructure, as README.md's Builds says" 'gh variable get DELIVERY_APP_ID --repo cygnet-insights/l4-infrastructure'
```

```sh
if [ -n "$missing" ]; then printf 'Not ready. Do each of these, then run the check again:\n%s' "$missing"; false; else echo Ready.; fi
```

## Removing `stg`

Remove it here before you take it out of `platform.yaml`: the pull request that drops it deletes these steps and its
roots, while what it runs keeps running. In a new shell, run "In a later session" first.

### Its credentials

Your own AWS credentials, which EKS admits as cluster admin since they first applied the cluster root, or since the
cluster root's `admins` names them, as the context `l4-stg`, which every step here names. A removal
run again after one that took the cluster finds none, and goes on; a cluster EKS can't say is gone stops the run:

```sh
if found="$(aws eks describe-cluster --name l4-stg --region us-east-1 2>&1)"; then
  aws eks update-kubeconfig --name l4-stg --region us-east-1 --alias l4-stg
else
  case "$found" in
    *ResourceNotFoundException*) echo "no cluster l4-stg: an earlier removal took it, so there is nothing to reach" ;;
    *) echo "could not tell whether cluster l4-stg stands: $found" >&2; false ;;
  esac
fi
```

### GitOps off

Argo CD removes everything it runs, then the routes go, and their DNS records with them. The removal's applies set
their variables on the command line, over what `terraform.tfvars` says, so each applies at once rather than from a
saved plan, which would refuse values that differ from the file's; read each step before you run it. The apply reaches
Argo CD's module alone, so a platform root a bring-up left half-made isn't made whole on the way out, waits included;
one that holds no Argo CD, as after a bring-up that stopped early or a removal whose destroy took it, is left alone,
since Argo CD isn't there to wait for:

```sh
tofu -chdir=tofu/envs/stg/platform init
if [ -n "$(tofu -chdir=tofu/envs/stg/platform state list module.gitops)" ]; then
  tofu -chdir=tofu/envs/stg/platform apply -auto-approve -target=module.gitops -var 'gitops_root=null'
  for attempt in $(seq 60); do
    [ -z "$(kubectl --context l4-stg get -n argocd applications.argoproj.io -o name)" ] && break
    [ "$attempt" -lt 60 ] || { echo "an Application is still there after 15 minutes"; false; }
    sleep 15
  done
  kubectl --context l4-stg delete httproute --all --all-namespaces --wait
  sleep 120
fi
```

### Lift `cluster`'s deletion protection

The apply reaches only what the protection is on, and only while the root still holds it, so a removal run again after
a destroy that stopped halfway makes nothing that destroy took:

```sh
tofu -chdir=tofu/envs/stg/cluster init
if [ -n "$(tofu -chdir=tofu/envs/stg/cluster state list module.zone)" ]; then
  tofu -chdir=tofu/envs/stg/cluster apply -auto-approve -target=module.zone -var deletion_protection=false
fi
```

### PushSecrets let go

A data service's PushSecret deletes what it pushed to the secret store as it goes, its finalizer waits for that, and
the destroy below waits for the finalizer. One whose store refuses the delete would hold the destroy until it times
out, so they go here first, while External Secrets still runs, and any still there after five minutes is let go: this
environment's secrets are deleted from the store once the destroy is done. Only while the platform root holds the
bridge, which runs External Secrets:

```sh
tofu -chdir=tofu/envs/stg/platform init
if [ -n "$(tofu -chdir=tofu/envs/stg/platform state list module.bridge)" ]; then
  kubectl --context l4-stg delete pushsecrets.external-secrets.io --all --all-namespaces --wait --timeout=5m ||
    echo "a PushSecret is still there after five minutes: letting it go"
  kubectl --context l4-stg get pushsecrets.external-secrets.io --all-namespaces -o jsonpath='{range .items[*]}{.metadata.namespace} {.metadata.name}{"\n"}{end}' |
    while read -r namespace name; do
      kubectl --context l4-stg patch pushsecrets.external-secrets.io -n "$namespace" "$name" --type merge -p '{"metadata":{"finalizers":null}}'
    done
fi
```

### Its volumes

A volume claim's disk is made by the cluster's storage driver, not by OpenTofu, so a destroy never sees it, and a
cluster that goes leaves it behind, still billed. It goes only with its claim, while the driver still runs, and the
destroy below takes the driver with the platform.
So the data services in the cluster go first, which hold their claims, then every claim, and the block waits until
each volume is gone. Only while the platform root holds the storage, so a removal run again after the destroy took it
goes on:

```sh
tofu -chdir=tofu/envs/stg/platform init
if [ -n "$(tofu -chdir=tofu/envs/stg/platform state list module.storage)" ]; then
  kubectl --context l4-stg delete persistentvolumeclaims --all --all-namespaces --wait --timeout=10m
  for attempt in $(seq 40); do
    [ -z "$(kubectl --context l4-stg get persistentvolumes -o name)" ] && break
    [ "$attempt" -lt 40 ] || { echo "a volume is still there after ten minutes:"; kubectl --context l4-stg get persistentvolumes; false; }
    sleep 15
  done
fi
```

### The platform, then the cluster

If the platform's destroy stops, the block lists what the cluster is still deleting and the finalizers each one waits
on, which is what an uninstall that timed out was waiting for; resolve those, then run the step again. A node that
goes can leave a network interface of the VPC CNI's behind, which holds its subnet: if the cluster's destroy stops on
one, the interfaces it left are deleted and the destroy runs again.

```sh
tofu -chdir=tofu/envs/stg/platform init
tofu -chdir=tofu/envs/stg/platform destroy -auto-approve -var 'gitops_root=null' || {
  echo "the platform's destroy stopped; what the cluster is still deleting, and the finalizers each one waits on:"
  for kind in $(kubectl --context l4-stg api-resources --verbs=list -o name); do
    kubectl --context l4-stg get "$kind" --all-namespaces -o json 2>/dev/null |
      jq -r --arg kind "$kind" '.items[] | select(.metadata.deletionTimestamp) | "\($kind) \(.metadata.namespace // "-")/\(.metadata.name): \((.metadata.finalizers // []) | join(", "))"' || true
  done
  false
}
tofu -chdir=tofu/envs/stg/cluster init
tofu -chdir=tofu/envs/stg/cluster destroy -auto-approve -var deletion_protection=false || {
  for interface in $(aws ec2 describe-network-interfaces --region us-east-1 --filters Name=tag:cluster.k8s.amazonaws.com/name,Values=l4-stg Name=status,Values=available --query 'NetworkInterfaces[].NetworkInterfaceId' --output text); do
    aws ec2 delete-network-interface --region us-east-1 --network-interface-id "$interface"
  done
  tofu -chdir=tofu/envs/stg/cluster destroy -auto-approve -var deletion_protection=false
}
```

### Its secrets and Argo CD's key

Every secret under the cluster's name, the platform's own among them, which outlive the cluster in Secrets Manager,
deleted at once, since a recovery window would hold their names:

```sh
for secret in $(aws secretsmanager list-secrets --region us-east-1 --include-planned-deletion --filters Key=name,Values=l4-stg/ --query 'SecretList[].Name' --output text); do
  aws secretsmanager delete-secret --region us-east-1 --secret-id "$secret" --force-delete-without-recovery >/dev/null
done
```

```sh
for key in $(gh repo deploy-key list --repo cygnet-insights/l4-infrastructure --json id,title --jq '.[] | select(.title == "argocd l4-stg") | .id'); do
  gh repo deploy-key delete "$key" --repo cygnet-insights/l4-infrastructure
done
```

## Removing `prod`

Remove it here before you take it out of `platform.yaml`: the pull request that drops it deletes these steps and its
roots, while what it runs keeps running. In a new shell, run "In a later session" first.

### Its credentials

Your own AWS credentials, which EKS admits as cluster admin since they first applied the cluster root, or since the
cluster root's `admins` names them, as the context `l4-prod`, which every step here names. A removal
run again after one that took the cluster finds none, and goes on; a cluster EKS can't say is gone stops the run:

```sh
if found="$(aws eks describe-cluster --name l4-prod --region us-east-1 2>&1)"; then
  aws eks update-kubeconfig --name l4-prod --region us-east-1 --alias l4-prod
else
  case "$found" in
    *ResourceNotFoundException*) echo "no cluster l4-prod: an earlier removal took it, so there is nothing to reach" ;;
    *) echo "could not tell whether cluster l4-prod stands: $found" >&2; false ;;
  esac
fi
```

### GitOps off

Argo CD removes everything it runs, then the routes go, and their DNS records with them. The removal's applies set
their variables on the command line, over what `terraform.tfvars` says, so each applies at once rather than from a
saved plan, which would refuse values that differ from the file's; read each step before you run it. The apply reaches
Argo CD's module alone, so a platform root a bring-up left half-made isn't made whole on the way out, waits included;
one that holds no Argo CD, as after a bring-up that stopped early or a removal whose destroy took it, is left alone,
since Argo CD isn't there to wait for:

```sh
tofu -chdir=tofu/envs/prod/platform init
if [ -n "$(tofu -chdir=tofu/envs/prod/platform state list module.gitops)" ]; then
  tofu -chdir=tofu/envs/prod/platform apply -auto-approve -target=module.gitops -var 'gitops_root=null'
  for attempt in $(seq 60); do
    [ -z "$(kubectl --context l4-prod get -n argocd applications.argoproj.io -o name)" ] && break
    [ "$attempt" -lt 60 ] || { echo "an Application is still there after 15 minutes"; false; }
    sleep 15
  done
  kubectl --context l4-prod delete httproute --all --all-namespaces --wait
  sleep 120
fi
```

### Lift `cluster`'s deletion protection

The apply reaches only what the protection is on, and only while the root still holds it, so a removal run again after
a destroy that stopped halfway makes nothing that destroy took:

```sh
tofu -chdir=tofu/envs/prod/cluster init
if [ -n "$(tofu -chdir=tofu/envs/prod/cluster state list module.zone)" ]; then
  tofu -chdir=tofu/envs/prod/cluster apply -auto-approve -target=module.zone -var deletion_protection=false
fi
```

### PushSecrets let go

A data service's PushSecret deletes what it pushed to the secret store as it goes, its finalizer waits for that, and
the destroy below waits for the finalizer. One whose store refuses the delete would hold the destroy until it times
out, so they go here first, while External Secrets still runs, and any still there after five minutes is let go: this
environment's secrets are deleted from the store once the destroy is done. Only while the platform root holds the
bridge, which runs External Secrets:

```sh
tofu -chdir=tofu/envs/prod/platform init
if [ -n "$(tofu -chdir=tofu/envs/prod/platform state list module.bridge)" ]; then
  kubectl --context l4-prod delete pushsecrets.external-secrets.io --all --all-namespaces --wait --timeout=5m ||
    echo "a PushSecret is still there after five minutes: letting it go"
  kubectl --context l4-prod get pushsecrets.external-secrets.io --all-namespaces -o jsonpath='{range .items[*]}{.metadata.namespace} {.metadata.name}{"\n"}{end}' |
    while read -r namespace name; do
      kubectl --context l4-prod patch pushsecrets.external-secrets.io -n "$namespace" "$name" --type merge -p '{"metadata":{"finalizers":null}}'
    done
fi
```

### Its volumes

A volume claim's disk is made by the cluster's storage driver, not by OpenTofu, so a destroy never sees it, and a
cluster that goes leaves it behind, still billed. It goes only with its claim, while the driver still runs, and the
destroy below takes the driver with the platform.
So the data services in the cluster go first, which hold their claims, then every claim, and the block waits until
each volume is gone. Only while the platform root holds the storage, so a removal run again after the destroy took it
goes on:

```sh
tofu -chdir=tofu/envs/prod/platform init
if [ -n "$(tofu -chdir=tofu/envs/prod/platform state list module.storage)" ]; then
  kubectl --context l4-prod delete persistentvolumeclaims --all --all-namespaces --wait --timeout=10m
  for attempt in $(seq 40); do
    [ -z "$(kubectl --context l4-prod get persistentvolumes -o name)" ] && break
    [ "$attempt" -lt 40 ] || { echo "a volume is still there after ten minutes:"; kubectl --context l4-prod get persistentvolumes; false; }
    sleep 15
  done
fi
```

### The platform, then the cluster

If the platform's destroy stops, the block lists what the cluster is still deleting and the finalizers each one waits
on, which is what an uninstall that timed out was waiting for; resolve those, then run the step again. A node that
goes can leave a network interface of the VPC CNI's behind, which holds its subnet: if the cluster's destroy stops on
one, the interfaces it left are deleted and the destroy runs again.

```sh
tofu -chdir=tofu/envs/prod/platform init
tofu -chdir=tofu/envs/prod/platform destroy -auto-approve -var 'gitops_root=null' || {
  echo "the platform's destroy stopped; what the cluster is still deleting, and the finalizers each one waits on:"
  for kind in $(kubectl --context l4-prod api-resources --verbs=list -o name); do
    kubectl --context l4-prod get "$kind" --all-namespaces -o json 2>/dev/null |
      jq -r --arg kind "$kind" '.items[] | select(.metadata.deletionTimestamp) | "\($kind) \(.metadata.namespace // "-")/\(.metadata.name): \((.metadata.finalizers // []) | join(", "))"' || true
  done
  false
}
tofu -chdir=tofu/envs/prod/cluster init
tofu -chdir=tofu/envs/prod/cluster destroy -auto-approve -var deletion_protection=false || {
  for interface in $(aws ec2 describe-network-interfaces --region us-east-1 --filters Name=tag:cluster.k8s.amazonaws.com/name,Values=l4-prod Name=status,Values=available --query 'NetworkInterfaces[].NetworkInterfaceId' --output text); do
    aws ec2 delete-network-interface --region us-east-1 --network-interface-id "$interface"
  done
  tofu -chdir=tofu/envs/prod/cluster destroy -auto-approve -var deletion_protection=false
}
```

### Its secrets and Argo CD's key

Every secret under the cluster's name, the platform's own among them, which outlive the cluster in Secrets Manager,
deleted at once, since a recovery window would hold their names:

```sh
for secret in $(aws secretsmanager list-secrets --region us-east-1 --include-planned-deletion --filters Key=name,Values=l4-prod/ --query 'SecretList[].Name' --output text); do
  aws secretsmanager delete-secret --region us-east-1 --secret-id "$secret" --force-delete-without-recovery >/dev/null
done
```

```sh
for key in $(gh repo deploy-key list --repo cygnet-insights/l4-infrastructure --json id,title --jq '.[] | select(.title == "argocd l4-prod") | .id'); do
  gh repo deploy-key delete "$key" --repo cygnet-insights/l4-infrastructure
done
```

## Removing the stores

### Every environment removed

The state's store holds what a failed removal needs to run again, so the stores go only once no root's state holds
anything. The block reads each root's state while the store stands, and stops, naming what is left, when one still
holds resources or could not be read, a sign-in that has run out among the causes; stop there too, and remove that
environment first:

```sh
reads="$(mktemp -d)"
: >"$reads/unread"
present() {
  local what="$1"
  shift
  if "$@" >/dev/null 2>"$reads/answer"; then return 0; fi
  grep -q -E 'NotFound|NoSuch|NOT_FOUND|Not Found|\(404\)|code=404|: 404|was not found|could not be found' "$reads/answer" && return 1
  printf -- '- %s: %s\n' "$what" "$(head -n 1 "$reads/answer")" >>"$reads/unread"
  return 1
}
listed() {
  local what="$1"
  shift
  "$@" 2>"$reads/answer" || printf -- '- %s: %s\n' "$what" "$(head -n 1 "$reads/answer")" >>"$reads/unread"
}
standing=""
stands=""
if present "the state's bucket l4-tofu-state" aws s3api head-bucket --bucket l4-tofu-state --region us-west-2; then stands=yes; fi
if [ -n "$stands" ] && present "tofu/envs/stg/platform's state" tofu -chdir=tofu/envs/stg/platform init -input=false; then
  [ -z "$(listed "tofu/envs/stg/platform's state" tofu -chdir=tofu/envs/stg/platform state list)" ] || standing="$standing- tofu/envs/stg/platform: make down ENV=stg"$'\n'
fi
if [ -n "$stands" ] && present "tofu/envs/stg/cluster's state" tofu -chdir=tofu/envs/stg/cluster init -input=false; then
  [ -z "$(listed "tofu/envs/stg/cluster's state" tofu -chdir=tofu/envs/stg/cluster state list)" ] || standing="$standing- tofu/envs/stg/cluster: make down ENV=stg"$'\n'
fi
if [ -n "$stands" ] && present "tofu/envs/prod/platform's state" tofu -chdir=tofu/envs/prod/platform init -input=false; then
  [ -z "$(listed "tofu/envs/prod/platform's state" tofu -chdir=tofu/envs/prod/platform state list)" ] || standing="$standing- tofu/envs/prod/platform: make down ENV=prod"$'\n'
fi
if [ -n "$stands" ] && present "tofu/envs/prod/cluster's state" tofu -chdir=tofu/envs/prod/cluster init -input=false; then
  [ -z "$(listed "tofu/envs/prod/cluster's state" tofu -chdir=tofu/envs/prod/cluster state list)" ] || standing="$standing- tofu/envs/prod/cluster: make down ENV=prod"$'\n'
fi
unread="$(cat "$reads/unread")"
rm -rf "$reads"
[ -z "$unread" ] || printf 'Could not tell whether these are there, so nothing of theirs was changed; sign in again or fix each, then run this step again:\n%s\n' "$unread"
[ -z "$standing" ] || printf 'These roots still hold resources, so the stores stay; remove each environment first:\n%s' "$standing"
[ -z "$standing$unread" ]
```

### The stores and their keys

Each command skips what is already gone, so the step runs again after a partial removal, and leaves alone what it
could not read, naming it:

```sh
reads="$(mktemp -d)"
: >"$reads/unread"
present() {
  local what="$1"
  shift
  if "$@" >/dev/null 2>"$reads/answer"; then return 0; fi
  grep -q -E 'NotFound|NoSuch|NOT_FOUND|Not Found|\(404\)|code=404|: 404|was not found|could not be found' "$reads/answer" && return 1
  printf -- '- %s: %s\n' "$what" "$(head -n 1 "$reads/answer")" >>"$reads/unread"
  return 1
}
listed() {
  local what="$1"
  shift
  "$@" 2>"$reads/answer" || printf -- '- %s: %s\n' "$what" "$(head -n 1 "$reads/answer")" >>"$reads/unread"
}
if present "the off-site user l4-offsite" aws iam get-user --user-name l4-offsite; then
  for key in $(aws iam list-access-keys --user-name l4-offsite --query 'AccessKeyMetadata[].AccessKeyId' --output text); do
    aws iam delete-access-key --user-name l4-offsite --access-key-id "$key"
  done
  aws iam delete-user-policy --user-name l4-offsite --policy-name offsite
  aws iam delete-user --user-name l4-offsite
fi
if present "the off-site bucket l4-offsite" aws s3api head-bucket --bucket l4-offsite --region us-west-2; then
  aws s3api list-object-versions --bucket l4-offsite --region us-west-2 \
    --query '[Versions, DeleteMarkers][][].[Key, VersionId]' --output text |
    while read -r key version; do
      [ "$key" = None ] || aws s3api delete-object --bucket l4-offsite --region us-west-2 --key "$key" --version-id "$version" </dev/null
    done
  aws s3api delete-bucket --bucket l4-offsite --region us-west-2
fi
if present "the state's bucket l4-tofu-state" aws s3api head-bucket --bucket l4-tofu-state --region us-west-2; then
  aws s3 rb s3://l4-tofu-state --force --region us-west-2
fi
unread="$(cat "$reads/unread")"
rm -rf "$reads"
[ -z "$unread" ] || printf 'Could not tell whether these are there, so nothing of theirs was changed; sign in again or fix each, then run this step again:\n%s\n' "$unread"
[ -z "$unread" ]
```

### Check nothing is left

Each line looks for something the removal should have taken, and the block lists whatever is still there, with the
command that removes it, and whatever it could not read, since an answer it could not get is no answer that nothing
is there:

```sh
left=""
setting() {
  local value
  value="$(sed -n "s/^$2[[:space:]]*=[[:space:]]*//p" "$1/terraform.tfvars" 2>/dev/null | tail -n 1 | sed -e 's/[[:space:]]*#.*$//' -e 's/^"\(.*\)"$/\1/')"
  printf '%s' "${value:-$(printenv "TF_VAR_$2")}"
}
reads="$(mktemp -d)"
: >"$reads/unread"
present() {
  local what="$1"
  shift
  if "$@" >/dev/null 2>"$reads/answer"; then return 0; fi
  grep -q -E 'NotFound|NoSuch|NOT_FOUND|Not Found|\(404\)|code=404|: 404|was not found|could not be found' "$reads/answer" && return 1
  printf -- '- %s: %s\n' "$what" "$(head -n 1 "$reads/answer")" >>"$reads/unread"
  return 1
}
listed() {
  local what="$1"
  shift
  "$@" 2>"$reads/answer" || printf -- '- %s: %s\n' "$what" "$(head -n 1 "$reads/answer")" >>"$reads/unread"
}
if present "the cluster l4-stg" aws eks describe-cluster --name l4-stg --region us-east-1; then
  left="$left- the cluster l4-stg: tofu -chdir=tofu/envs/stg/cluster destroy, after the platform's"$'\n'
fi
if [ -n "$(listed "the secrets named l4-stg/*" aws secretsmanager list-secrets --region us-east-1 --filters Key=name,Values=l4-stg/ --query 'SecretList[].Name' --output text)" ]; then
  left="$left- secrets named l4-stg/*: aws secretsmanager delete-secret --force-delete-without-recovery each"$'\n'
fi
for balancer in $(listed "l4-stg's load balancers" aws resourcegroupstaggingapi get-resources --region us-east-1 --tag-filters Key=elbv2.k8s.aws/cluster,Values=l4-stg --resource-type-filters elasticloadbalancing:loadbalancer --query 'ResourceTagMappingList[].ResourceARN' --output text); do
  left="$left- the load balancer $balancer, which the cluster's load balancer controller made: aws elbv2 delete-load-balancer --load-balancer-arn $balancer"$'\n'
done
for volume in $(listed "l4-stg's volumes" aws ec2 describe-volumes --region us-east-1 --filters Name=tag:KubernetesCluster,Values=l4-stg --query 'Volumes[].VolumeId' --output text); do
  left="$left- the volume $volume, which a volume claim of l4-stg's made: aws ec2 delete-volume --region us-east-1 --volume-id $volume"$'\n'
done
for files in $(listed "l4-stg's shared file system" aws efs describe-file-systems --region us-east-1 --query "FileSystems[?Name=='l4-stg-rwx'].FileSystemId" --output text); do
  left="$left- the EFS file system $files, which the shared volumes used: aws efs delete-mount-target for each of aws efs describe-mount-targets --region us-east-1 --file-system-id $files, then aws efs delete-file-system --region us-east-1 --file-system-id $files"$'\n'
done
if present "the cluster l4-prod" aws eks describe-cluster --name l4-prod --region us-east-1; then
  left="$left- the cluster l4-prod: tofu -chdir=tofu/envs/prod/cluster destroy, after the platform's"$'\n'
fi
if [ -n "$(listed "the secrets named l4-prod/*" aws secretsmanager list-secrets --region us-east-1 --filters Key=name,Values=l4-prod/ --query 'SecretList[].Name' --output text)" ]; then
  left="$left- secrets named l4-prod/*: aws secretsmanager delete-secret --force-delete-without-recovery each"$'\n'
fi
for balancer in $(listed "l4-prod's load balancers" aws resourcegroupstaggingapi get-resources --region us-east-1 --tag-filters Key=elbv2.k8s.aws/cluster,Values=l4-prod --resource-type-filters elasticloadbalancing:loadbalancer --query 'ResourceTagMappingList[].ResourceARN' --output text); do
  left="$left- the load balancer $balancer, which the cluster's load balancer controller made: aws elbv2 delete-load-balancer --load-balancer-arn $balancer"$'\n'
done
for volume in $(listed "l4-prod's volumes" aws ec2 describe-volumes --region us-east-1 --filters Name=tag:KubernetesCluster,Values=l4-prod --query 'Volumes[].VolumeId' --output text); do
  left="$left- the volume $volume, which a volume claim of l4-prod's made: aws ec2 delete-volume --region us-east-1 --volume-id $volume"$'\n'
done
for files in $(listed "l4-prod's shared file system" aws efs describe-file-systems --region us-east-1 --query "FileSystems[?Name=='l4-prod-rwx'].FileSystemId" --output text); do
  left="$left- the EFS file system $files, which the shared volumes used: aws efs delete-mount-target for each of aws efs describe-mount-targets --region us-east-1 --file-system-id $files, then aws efs delete-file-system --region us-east-1 --file-system-id $files"$'\n'
done
if present "the off-site bucket l4-offsite" aws s3api head-bucket --bucket l4-offsite --region us-west-2; then
  left="$left- the off-site bucket l4-offsite: delete its every version, then the bucket"$'\n'
fi
if present "the state's bucket l4-tofu-state" aws s3api head-bucket --bucket l4-tofu-state --region us-west-2; then
  left="$left- the state's bucket l4-tofu-state: aws s3 rb s3://l4-tofu-state --force"$'\n'
fi
if present "the off-site user l4-offsite" aws iam get-user --user-name l4-offsite; then
  left="$left- the off-site user l4-offsite: delete its access keys and policy, then aws iam delete-user --user-name l4-offsite"$'\n'
fi
hosted() { aws route53 list-hosted-zones-by-name --dns-name "$1." --max-items 1 --output json 2>/dev/null | jq -r --arg name "$1." '.HostedZones[] | select(.Name == $name and (.Config.PrivateZone | not)) | .Id' || true; }
published() { [ -n "$1" ] && aws route53 list-resource-record-sets --hosted-zone-id "$1" --start-record-name "$2." --max-items 1 --output json | jq -e --arg name "$2." 'any(.ResourceRecordSets[]; .Name == $name)' >/dev/null; }
zone="$(setting tofu/envs/stg/cluster zone)"
hosted_zone="$(listed "Route 53's hosted zone for $zone" aws route53 list-hosted-zones-by-name --dns-name "$zone." --max-items 1 --output json | jq -r --arg name "$zone." '.HostedZones[] | select(.Name == $name and (.Config.PrivateZone | not)) | .Id')"
names="app.stg.l4.example.com site.stg.l4.example.com login.$zone"
for host in $names; do
  if published "$hosted_zone" "$host"; then
    left="$left- the record at $host in Route 53: delete it in the hosted zone"$'\n'
  fi
done
zone="$(setting tofu/envs/prod/cluster zone)"
hosted_zone="$(listed "Route 53's hosted zone for $zone" aws route53 list-hosted-zones-by-name --dns-name "$zone." --max-items 1 --output json | jq -r --arg name "$zone." '.HostedZones[] | select(.Name == $name and (.Config.PrivateZone | not)) | .Id')"
names="app.l4.example.com site.l4.example.com login.$zone"
for host in $names; do
  if published "$hosted_zone" "$host"; then
    left="$left- the record at $host in Route 53: delete it in the hosted zone"$'\n'
  fi
done
if [ -n "$(listed "the deploy keys on cygnet-insights/l4-infrastructure" gh api repos/cygnet-insights/l4-infrastructure/keys --jq '.[] | select(.title == "argocd l4-stg") | .id')" ]; then
  left="$left- Argo CD's deploy key 'argocd l4-stg' on cygnet-insights/l4-infrastructure: gh repo deploy-key list --repo cygnet-insights/l4-infrastructure, then gh repo deploy-key delete"$'\n'
fi
if [ -n "$(listed "the deploy keys on cygnet-insights/l4-infrastructure" gh api repos/cygnet-insights/l4-infrastructure/keys --jq '.[] | select(.title == "argocd l4-prod") | .id')" ]; then
  left="$left- Argo CD's deploy key 'argocd l4-prod' on cygnet-insights/l4-infrastructure: gh repo deploy-key list --repo cygnet-insights/l4-infrastructure, then gh repo deploy-key delete"$'\n'
fi
unread="$(cat "$reads/unread")"
rm -rf "$reads"
[ -z "$unread" ] || printf 'Could not tell whether these are there, so nothing of theirs was changed; sign in again or fix each, then run this step again:\n%s\n' "$unread"
[ -z "$left" ] || printf 'Still there; remove each, then run this step again:\n%s' "$left"
[ -z "$left$unread" ]
```
