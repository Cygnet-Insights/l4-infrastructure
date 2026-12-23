<!-- generated — edit in custom/, not here -->
# l4-infrastructure

Everything that runs l4's workloads, as code l4 owns: a Kubernetes cluster per environment
(`prod` and `stg`) from the `aws-eks` landing zone, the data services the workloads use, the platform
services that watch, guard, back up and cost them, and the workloads themselves, kept in step with this repository by
Argo CD. Nothing here needs its provider to run: every module is copied in under `tofu/modules/`, and the state, the
secrets and the clusters are l4's.

What is where:

| Path | What it holds |
|---|---|
| `tofu/envs/<env>/cluster/` | each environment's cluster: the landing zone's network, cluster and nodes, applied first |
| `tofu/envs/<env>/platform/` | what runs on it: the cluster's components, the data services and Argo CD, which read the cluster's outputs from its state; in each root, `main.tf`, the inputs in `variables.tf` and l4's values in `terraform.tfvars` |
| `tofu/modules/` | the modules every environment shares, copied verbatim and hashed in `tofu/modules.lock.json`; `tofu/` holds OpenTofu's code alone, so stock Terraform runs it too |
| `charts/archetypes/`, `charts/platform-services/` | the charts Argo CD syncs: the workloads' shared templates and the platform services' own objects |
| `charts/`, its other folders | each module's own charts, at the module's path, which OpenTofu installs with each apply, before Argo CD runs |
| `gitops/envs/<env>/root/` | what Argo CD runs in the environment: the platform services and the workloads |
| `gitops/envs/<env>/apps/<app>/` | each workload: the chart's values, resolved |
| `gitops/platform/` | the platform services' values |
| `delivery/` | what your CI builds from: the dispatch callers your app repositories copy in, and each preset's base image with its digest |
| `.github/workflows/` | the checks every pull request runs, and the workflows that build, sign and bump your images |
| `status/gatus.yaml` | the checks behind your status page, which probe your apps from outside your infrastructure |
| `custom/` | yours: your own infrastructure, values, patches and apps, never changed by an upgrade (`docs/CUSTOMIZING.md`) |
| `docs/` | the rest of the documentation, and room for your own: `ARCHITECTURE.md`, what this repository builds, in prose; `CUSTOMIZING.md`, every way to extend it, and when; `SETUP.md`, each environment's bring-up and removal, as commands that run as written |
| `Makefile`, `.platform/scripts/` | the commands, as targets `make` lists: each environment's bring-up and removal, which `.platform/scripts/setup.sh` runs from `docs/SETUP.md`'s own steps as they are written, a plan or an apply of one root, and the checks every pull request runs, which `.platform/scripts/checks.sh` holds |
| `.platform/manifest.json` | the hash of every generated file, so a hand-edit shows |

## Before the first apply

`docs/SETUP.md` holds this section, "Plan and apply" and "Bring up GitOps" as commands, and how to remove an environment;
its "Check everything" tests each prerequisite first, and "In a later session" brings back what a new shell lacks.

Once per environment, in l4's own accounts:

1. This repository on the host Argo CD reads, this checkout pushed to it (`docs/SETUP.md`'s "The repository").
1. The landing zone's accounts and tokens, which each root's `variables.tf` names, each sensitive one marked so.
1. Two buckets in the object store in `us-west-2`: `l4-tofu-state`, **unversioned**, for the state
   (S3 would take both the lock and versions, but every zone keeps the state one way), and `l4-offsite`,
   versioned, for the backups and the state's history, with a lifecycle rule that expires noncurrent versions after
   90 days. One access key for each. The history holds the state, and the state holds the clusters' admin
   credentials: keep `l4-offsite`'s key as close as the state's.
1. A cosign key pair: CI signs the images it builds into `ghcr.io/cygnet-insights` with the private key, and the clusters admit
   only images signed with the public one, which `platform.yaml` holds.
1. A GitHub OAuth app, its callback `https://login.<zone>/callback`, for signing in. Name l4's organization
   as `github_organization` in the platform root's `terraform.tfvars` to admit its members alone; without one, any
   GitHub account signs in, and gets only what its email is granted.
1. Fill in `terraform.tfvars` in `tofu/envs/<env>/cluster/` and in `tofu/envs/<env>/platform/`.

## Plan and apply

Secrets never go in a file here. Sign in as `docs/SETUP.md`'s "Signing in" says, so the commands and OpenTofu reach the
state's bucket, export every input `variables.tf` marks sensitive, as `TF_VAR_<name>`, then run OpenTofu in each of
the environment's two roots, `cluster` first, then `platform`, which reads the cluster's outputs from its state. In a
new shell, `docs/SETUP.md`'s "In a later session" brings these back:

```sh
export AWS_PROFILE=…                                         # or the state bucket's own key, where it has one
export TF_VAR_<name>=…                                       # each sensitive input
cd tofu/envs/stg/<root>                          # cluster, then platform
tofu init
tofu plan -out plan
tofu apply plan
tofu state pull | AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key" \
  aws s3 cp - s3://l4-offsite/tofu-state/stg/<root>.tfstate
```

The last command keeps the state's history: the state bucket is locked but unversioned, so after every apply its
state is copied to the versioned offsite bucket, where each copy is a version.
`make plan ENV=<env> ROOT=<cluster or platform>` plans one root and `make apply` applies it, as the bring-up in
`docs/SETUP.md` does, after the steps a new shell takes there. Change `stg` first, then `prod`. Every change goes through a pull request, and
its checks (`.github/workflows/`, which `make checks` runs on your machine) validate it before review.

## Restore the state

To go back to a root's state as it was after an earlier apply, list the copies, fetch one, and push it:

```sh
export AWS_ACCESS_KEY_ID="$TF_VAR_offsite_access_key" AWS_SECRET_ACCESS_KEY="$TF_VAR_offsite_secret_key"
aws s3api list-object-versions --bucket l4-offsite --prefix tofu-state/stg/<root>.tfstate
aws s3api get-object --bucket l4-offsite --key tofu-state/stg/<root>.tfstate --version-id <version> state.json
cd tofu/envs/stg/<root> && tofu state push -force ../../../../state.json && rm ../../../../state.json
```

`tofu state push` refuses a state older than the current one unless forced; force it only to go back on purpose, then
plan, and read the plan before applying anything.

## Bring up GitOps

Argo CD is installed by the platform root's first apply, with nothing to run yet. Once the bare cluster passes its conformance
checks, which your provider runs with you when the environment is handed over:

1. Make a read-only deploy key on this repository, and write its private half to the cluster's secret store at
   `l4/<env>/gitops`, property `ssh_private_key`.
2. Write each app's own secrets to the store at `l4/<env>/custom-<app>`, among them its first admin's
   password wherever the app takes one at its first start: those a workload's `secrets` name in `platform.yaml`,
   which reach it as variables or files, `docs/SETUP.md` writes from what you export; any other, which an app reads
   through `custom/`, you write ("Your own changes" shows how).
3. Set `gitops_root = { revision = "<branch>", path = "gitops/envs/<env>/root" }` in the platform root's
   `terraform.tfvars`, as its comment shows, and apply that root: `prod` follows branch `prod`, and every other environment `main`.

Argo CD then runs everything under `gitops/envs/<env>/root/` and keeps it as the repository says. A domain answers
from the first sync. So an app that takes no admin from its secrets, but hands its admin to whoever arrives first or
ships a default password, must be claimed at once. Or ship it `internal: true` first, claim it through
`kubectl port-forward`, and give it its domains after.

## Promote to prod

`prod` runs from branch `prod`, and every other environment from `main`. So a change lands on `main`, runs in
`stg` first, and reaches `prod` only once you merge it into `prod`:

1. Once, create `prod` from `main` (`git push origin main:prod`), and protect it as you protect `main`: pull requests
   only, and no force-push.
2. To promote, open a pull request into `prod` from `main`, or from a branch at the commit `stg` ran, and
   merge it with a merge commit, so `prod` stays a point of `main`'s history. Never commit to `prod` directly.
3. Apply `prod` from a checkout of `prod`: `git switch prod` before `cd tofu/envs/prod/cluster`.

A platform upgrade takes the same path: its first pull request goes into `main`, and once `stg` has run it
for a few days with its checks green, a second pull request promotes that commit into `prod`.

## Deploy

CI builds each image, signs it with l4's key and publishes it under `ghcr.io/cygnet-insights`; a new version reaches
an environment when its digest changes in `gitops/envs/<env>/apps/<app>/image.yaml`, by pull request, a file that is
yours, so the change is never drift. Until the first build it names no image, and the app waits. Argo CD rolls each
version out; the clusters refuse an image that is not signed with l4's key.
An image you bring yourself is named by digest in `platform.yaml`, and a new one reaches the environments when the
spec changes and the repository is generated again.

## Builds

CI builds each app from its source repository, scans it at the `critical` gate, makes its SBOM and signs it with
l4's key, then opens the pull request that writes its digest into `stg`'s `image.yaml`, which
merges itself once repo-checks pass. A push to a source repository's `main` starts its apps' builds, and an app's `build-<app>`
workflow runs one by hand, from the Actions page, with the commit to build.

`prod` takes the same image by promotion: run **promote** with the app's name. It records prod's digest on `main`,
which `prod` does not follow, and opens the pull request into `prod` for you to merge with a merge commit.

A preset's build starts from its base image, which **base-images** builds, signs and records in
`delivery/base-images.yaml`, on an upgrade that changes it, weekly, and by hand. Until its first run, a build stops
and says so.

A pull request on a source repository starts `preview-site` and `preview-app` through the same dispatch, which builds its head and
writes or removes its previews on branch `previews` as the delivery app, as the README's "Previews" says;
**previews-sweep** removes those of closed pull requests each day, and by hand.

Once, before the first build:

1. **The key pair.** `cosign generate-key-pair github://cygnet-insights/l4-infrastructure` writes `COSIGN_PRIVATE_KEY`,
   `COSIGN_PASSWORD` and `COSIGN_PUBLIC_KEY` into this repository's Actions secrets. The public half is
   `delivery.supplyChain.publicKey` in `platform.yaml`, which the clusters admit images by; the private half stays
   here alone. Or hold the key in a cloud's KMS, which never lets it out: make an ECDSA P-256 signing key there, set
   this repository's variable `COSIGN_KEY` to its reference (`awskms:///<key ARN>`,
   `gcpkms://projects/<project>/locations/<location>/keyRings/<ring>/cryptoKeys/<key>` or
   `azurekms://<vault>.vault.azure.net/<key>`), and let the builds reach it through GitHub's OIDC, with no stored
   secret: on AWS, a role trusting `token.actions.githubusercontent.com` for this repository that may sign with the
   key and read its public half, in the variables `COSIGN_AWS_ROLE` and `COSIGN_AWS_REGION`; on Google Cloud, a
   workload identity provider for this repository in `COSIGN_GCP_PROVIDER`, holding the signer role on the key, or
   impersonating a service account that does, in `COSIGN_GCP_SERVICE_ACCOUNT`; on Azure, an app with a federated
   credential for this repository and the Key Vault Crypto User role on the key, in `COSIGN_AZURE_CLIENT_ID` and
   `COSIGN_AZURE_TENANT_ID`. `cosign public-key --key <reference>` prints the public half for `platform.yaml`.
2. **The delivery app**, `l4-delivery`: a GitHub App l4 owns, with read and write access to
   contents and pull requests on this repository and read access to contents and pull requests on `github.com/cygnet-insights/l4-source`, installed on those
   alone. Its id is this repository's variable `DELIVERY_APP_ID` and its private key the secret `DELIVERY_APP_KEY`.
3. **The dispatch app**, `l4-dispatch`: a second App, with write access to actions on this repository and
   nothing else, so it can only start builds. Its id and key are `DISPATCH_APP_ID` and `DISPATCH_APP_KEY` on each
   source repository, and each source repository takes its workflow from here:
   - `delivery/dispatch/l4-source.yml` into `github.com/cygnet-insights/l4-source`'s `.github/workflows/`
4. **This repository's settings**: allow auto-merge, and require repo-checks on `main` and `prod`, so a bump merges only
   once they pass.
5. **The clusters' read access**: GitHub makes each new package private, and the images stay so. The clusters pull
   them as a machine account l4 makes for that alone, with a classic personal access token of scope
   `read:packages`, the only kind GitHub's registry takes from outside Actions, set to expire within a year. Give the
   account read access to this repository: the packages its builds push inherit this repository's access.
   `docs/SETUP.md` writes the token to each environment's secret store, and a new token written there reaches the
   clusters within the hour.

## Previews

A pull request on an app's source repository, from a branch of that repository, gets a preview: the app built at its
head, scanned and signed as every build is, running at an address of its own until the pull request closes. A
pull request from a fork gets none, since its code would run with the builds' credentials.

In `stg`, a preview runs `site` at `site-pr-<n>.stg.l4.example.com` and `app` at `app-pr-<n>.stg.l4.example.com`, `<n>` being the pull request's number.

Each preview runs in a namespace of its own, `<namespace>-pr-<n>`, with one replica. It reads the environment's data
through each data service's read-only credential, kept at `<service>-read` in the secret store, so it shows what the
environment holds and any write it tries is refused; it reads the app's own secrets as the environment does. Each
read-only credential signs in as a user of its own, so the app must sign in with each credential's `user` as well as
its password, the cache's too, where the environment's own credential may be the service's default user. Your values
for the app under `custom/gitops/` reach it, your patches don't.

CI writes each preview as a file on branch `previews`, `<env>/<app>/<n>.yaml`, which it alone pushes, and Argo CD runs
a copy for each file, in the project `previews`, which admits those namespaces alone. Once a pull request
closes, its file goes, at once, and with it the copy and its namespace. Each day a sweep removes any
file whose pull request has closed, then pings the check `l4-<env>-previews` on Healthchecks.io:
give it a period of 1 day and a grace of 6 hours, so a sweep that stops running pages within 30 hours.

## Your own changes

Everything under `custom/` is yours, and an upgrade never touches it: your own OpenTofu module, values and patches on
the apps and platform services, apps of your own and workflows of your own. `docs/CUSTOMIZING.md` says how and when to use
each, which kinds of object you may add, how an app reads its own secrets and reaches outside the cluster, and what the
pull-request checks refuse.

## What it costs, roughly

At the infrastructure provider's list prices for `us-east-1`, read on 2026-11-30, before any discount
or commitment you hold: a guide to set a budget by, not a quote. Each month is 730 hours.

**`prod`: about 232.07 USD a month.**

| What | A month |
|---|---|
| 2 worker nodes, small | 109.79 |
| the managed control plane | 73.00 |
| the gateway's load balancer | 16.43 |
| the NAT gateways | 32.85 |

Left out: traffic leaving the cloud; storage priced by request: object storage, and the state's and off-site buckets; the provider's support plan, and taxes.

**`stg`: about 232.07 USD a month.**

| What | A month |
|---|---|
| 2 worker nodes, small | 109.79 |
| the managed control plane | 73.00 |
| the gateway's load balancer | 16.43 |
| the NAT gateways | 32.85 |

Left out: traffic leaving the cloud; storage priced by request: object storage, and the state's and off-site buckets; the provider's support plan, and taxes.

## Monitoring

Each cluster watches itself: Prometheus and Grafana in `monitoring`, the logs in VictoriaLogs, both kept in the
cluster.
VictoriaLogs keeps every pod's logs for 14d, then drops them; `platformServices.logs.retention` in
`platform.yaml` sets how long.
Four heartbeats leave it, to l4's own project on Healthchecks.io, the only address outside
l4's accounts the platform itself calls:

| Check | Pulse | Pages after |
|---|---|---|
| `l4-<env>-watchdog` | the cluster's alerting, every minute | 15 minutes without one |
| `l4-<env>-backup` | the daily backup succeeding, every hour while it is fresh | 12 hours without one |
| `l4-<env>-gateway` | the gateway's sentinel finding new routes accepted, every hour while it is fresh | 2 hours without one |
| `l4-<env>-gitops` | Argo CD in sync with this repository and the platform healthy, every hour while it is | 2 hours without one |

Their ping URLs live in the cluster's secret store at `l4/<env>/heartbeat` (properties `watchdog`, `backup`,
`gateway` and `gitops`), never in this repository; your provider's weekly drift check reads the gitops check, never
the cluster.

Where pull requests get previews, CI sends a fifth for each such environment, `l4-<env>-previews`, after each
day's sweep of the previews, and it pages after 30 hours without one. CI reads no secret store, so its ping URL is
CI's own secret, `HEARTBEAT_<ENV>_PREVIEWS`.

## Operating it

Argo CD and Grafana answer inside the cluster alone. Reach them over your cluster sign-in, with
`kubectl -n argocd port-forward svc/argocd-server 8080:443` (its admin password in Secret
`argocd-initial-admin-secret`) and `kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80`
(its admin password in Secret `grafana-admin`). To publish both behind your sign-in, list who may use them under
`access.operators` in `platform.yaml`.

## Access

People reach the clusters over l4's tailnet and sign in with GitHub through `https://login.<zone>` for
short-lived tokens. With `github_organization` set, its members alone sign in, and RBAC grants their teams what they
need, as the `oidc:` groups their teams become; without one, any GitHub account signs in and gets only what RBAC grants
its email.
The break-glass credential is the cluster's own admin configuration in the environment's state.

## Rotating the delivery account

Your provider reaches this repository with one GitHub account, `scaffold-l4-delivery`, and nothing else:
one token opens pull requests, a second only reads, for the weekly drift check. Each is rotated at least every 90
days; to rotate one yourself, revoke it in GitHub and tell your provider, or remove the account, which ends its access.

## Ending the service

Remove `scaffold-l4-delivery` from the organization. Nothing else changes: the clusters, the state and the
secrets are l4's, and this repository keeps working as it is; your provider removes the rest of its access
on its side. To move to Terraform instead of OpenTofu, take the Terraform version your provider hands over, the one
its checks verified at this repository's release: confirm the pull-request checks pass with it, regenerate each
`tofu/envs/<env>/<root>/` dependency lock with `terraform providers lock` for every platform you run on, use
`terraform` in place of `tofu` here, in `docs/SETUP.md` and in `docs/ARCHITECTURE.md`, and confirm `terraform plan` shows no
changes against the state, environment by environment.

## Your resources

What each environment serves and, once it is up, where its parts are in your provider's console. This section is
yours: `make resources ENV=<env>` writes an environment's list into it, you may add lines of your own between the two
`yours` markers in this file's source, and an upgrade keeps everything between them.

<!-- yours: begin -->
<!-- env prod: begin -->
### `prod`

- https://app.l4.example.com
- https://site.l4.example.com
- Its console's links, once it is up: `make resources ENV=prod`

<!-- env prod: end -->
<!-- env stg: begin -->
### `stg`

- https://app.stg.l4.example.com
- https://site.stg.l4.example.com
- Its console's links, once it is up: `make resources ENV=stg`

<!-- env stg: end -->
<!-- yours: end -->
