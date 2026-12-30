<!-- generated — edit in custom/, not here -->
# Customizing l4-infrastructure

Every file here is generated but those that are yours, and every file opens by saying which it is:

- `generated — edit in custom/, not here`: an upgrade rewrites the file. Edit one by hand and the next upgrade stops
  at it, listing it for you to move the change into `custom/` (an upgrade never overwrites your edit). The pull
  request checks also fail on it.
- `yours to edit — written once, never changed by an upgrade`: the file is yours from the day it is written.

What is yours:

- everything under `custom/`, the ways to extend the repository below;
- each root's `terraform.tfvars`, the inputs only you know;
- each app's `gitops/envs/<env>/apps/<app>/image.yaml` where your CI builds the app, which its bump rewrites;
- each app's configuration files, `gitops/envs/<env>/apps/<app>/files/`, where `platform.yaml` names them;
- `.gitignore`, and `delivery/base-images.yaml` where CI builds base images.

What is not here, because it comes from l4's platform spec, `platform.yaml`: the cluster's size, nodes and
site, the landing zone, the data services and their versions, replicas and backups, the workloads, their images,
domains, the services they read and their own secrets, and each platform service's profile. Ask your provider for the change; the
repository is generated again and the change arrives as a pull request.

## Settings: `terraform.tfvars`

Each environment has two roots, `tofu/envs/<env>/cluster/` and `tofu/envs/<env>/platform/`, and each has a
`terraform.tfvars` of the inputs only you know: the DNS zone and the addresses that reach the API in the cluster's,
the sign-in and Argo CD's root in the platform's. Each input is described in that root's `variables.tf`. Secrets never
go in a file: export each as `TF_VAR_<name>`. Change a value by pull request, then plan and apply that root.

## Your own infrastructure: OpenTofu

`custom/tofu/envs/<env>/` is a module each environment's platform root calls: put extra infrastructure there, a
bucket, a DNS record, an IAM role, and it is planned and applied with that root, in its state, with its providers.
It takes what the platform gives as `var.platform`, the platform root's outputs (`tofu/envs/<env>/platform/outputs.tf`).
Name each output you read in the variable's type, so an upgrade's checks fail at `tofu validate`, before anything
applies, should a new version stop giving it:

```hcl
variable "platform" {
  type      = object({ secret_store = any, dns = object({ zone = string }) })
  sensitive = true
}
```

Nothing of yours goes in the cluster root: the cluster comes from `platform.yaml`.

Name a module you call by its relative path (`source = "../../modules/shared"`), never a registry, git source, URL or
expression, and load only this repository's files in kustomizations and charts: each upgrade's checks refuse anything
else before any tool reads it, since fetched code could run where they run. Copy what you need under `custom/`.

## An app's values

`custom/gitops/values/<app>.yaml` sets values for an app in every environment, then
`custom/gitops/envs/<env>/values/<app>.yaml` in one environment, each over the generated values. Any key the app's chart
takes is allowed, as `charts/archetypes/<archetype>/values.schema.json` describes, and the checks hold your file to it.
Keep both files: the app's build reads them, so an empty one is `{}`.

```yaml
scaling:
  max: 12
```

## A platform service's values

The platform's own services take values the same way, by release: `custom/gitops/values/<release>.yaml`, then
`custom/gitops/envs/<env>/values/<release>.yaml`, each last over the service's own values. Neither exists until you
write it. Values alone: a platform service takes no patches, and the policy service takes additions only, since its
rules must stay whole. What `platform.yaml` decides for a release, how long the log store keeps logs, is set on its
Application above every values file, so a file can't override it: change `platform.yaml` instead.
This repository's releases: `backup`, `cost`, `kube-prometheus-stack`, `kyverno`, `observability`, `opencost`, `policy`, `velero`, `victoria-logs-collector`, `victoria-logs-single` and `vpa`.

## Patches

`custom/gitops/patches/<app>/kustomization.yaml` is a kustomize `Component` applied to an app after its chart renders,
then `custom/gitops/envs/<env>/patches/<app>/kustomization.yaml` in one environment. A patch whose target matches
nothing fails the checks, as it would otherwise do nothing. Keep both files: the app's build reads them.

Your patches and apps may add these kinds, the ones Argo CD's projects admit, and no other:
Certificate, CiliumNetworkPolicy, ConfigMap, CronJob, Deployment, ExternalSecret, GRPCRoute, HTTPRoute, HorizontalPodAutoscaler, Job, LimitRange, NetworkPolicy, PersistentVolumeClaim, PodDisruptionBudget, ResourceQuota, Role, RoleBinding, Rollout, ScaledObject, Service, ServiceAccount, ServiceMonitor, StatefulSet and VerticalPodAutoscaler. Never a Secret, and nothing cluster-wide.

## Your own apps

`custom/gitops/apps/<name>/`, a directory holding a `kustomization.yaml`, is an app of your own in every environment:
Argo CD's Application `custom-<name>`, in namespace `custom-<name>` or one of your apps' namespaces, in project
`custom`, which reaches no platform namespace and runs its pods under Pod Security `restricted`. Its name is lower-case
letters, digits and hyphens, at most 56 characters, and no app in `platform.yaml` is named `custom` or `custom-…`, so
the two never share a name. It takes over no object another app holds.

## An app's own secrets

An app's own keys, its first admin's password among them, live in the secret store at `l4/<env>/custom-<name>`.
Name them in the workload's `secrets` in `platform.yaml`, each with the variables or files it delivers: the platform
then reads them into the app as it reads a service's, `SETUP.md` asks for their values and writes them at each
environment's bring-up, and nothing here is needed. Ask your provider for that change.

For a key `platform.yaml` doesn't name, read it yourself, in `custom/gitops/envs/<env>/patches/<app>/`: an
`externalsecret.yaml`, and the variables the app expects added to its container in the `kustomization.yaml`:

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: <app>-custom
spec:
  refreshInterval: 1m
  secretStoreRef:
    kind: ClusterSecretStore
    name: platform
  target:
    name: <app>-custom
    creationPolicy: Owner
  dataFrom:
  - extract:
      key: l4/<env>/custom-<app>
```

```yaml
apiVersion: kustomize.config.k8s.io/v1alpha1
kind: Component
resources:
- externalsecret.yaml
patches:
- target:
    kind: Deployment
    name: <app>
  patch: |-
    - op: add
      path: /spec/template/spec/containers/0/env/-
      value: {name: ADMIN_PASSWORD, valueFrom: {secretKeyRef: {name: <app>-custom, key: ADMIN_PASSWORD}}}
```

Name the variable as the app expects it; write the secret before the app first starts, since most read their first
admin once.

## An app's configuration files

A file an app reads, each of its `files` in `platform.yaml`, is yours: `gitops/envs/<env>/apps/<app>/files/<name>`,
one in each environment, written once with comment lines to replace and never changed by an upgrade. It reaches the
app read-only at its path, and a change to it restarts the app. Write it before the environment's first sync.

A file marked `template: true` is rendered by External Secrets first, so it holds no credential: a value of the
app's own secrets goes in under its key's name, and a data service's under the variable the app gets it in,
`<SERVICE>_<KEY>`. Any function External Secrets' templates know works, and a name the store doesn't hold stops the
file until it does:


```yaml
database:
  host: "{{ .MAIN_HOST }}"
  password: "{{ .MAIN_PASSWORD }}"
signing_key: "{{ .SIGNING_KEY }}"
```

## Reaching outside the cluster

Workloads reach only their data services, the cluster's DNS and their own namespace, and the hosts each one's
`egress` names in `platform.yaml`, such as a payment provider or a mail API, which the README's "Reaching outside the
cluster" lists. For an address you name yourself, such as a partner's published range, add an egress rule for that
address and port to the app's NetworkPolicy, named for the app, in `custom/gitops/patches/<app>/kustomization.yaml`:

```yaml
apiVersion: kustomize.config.k8s.io/v1alpha1
kind: Component
patches:
- target:
    kind: NetworkPolicy
    name: <app>
  patch: |-
    - op: add
      path: /spec/egress/-
      value:
        to:
        - ipBlock:
            cidr: 203.0.113.0/24
        ports:
        - protocol: TCP
          port: 443
```

Name only the addresses and ports the app needs. A rule to `0.0.0.0/0` keeps out the cluster's own ranges and the
cloud's metadata service, as `egress` does: `except: [10.0.0.0/16, 169.254.0.0/16, 172.20.0.0/16]`.

## Workflows

`.github/workflows/custom-*.yml` are workflows of your own. The others are generated: an upgrade rewrites them, so
extend CI with a workflow of your own rather than by editing one of them.

## Commands

The `Makefile` is generated too. `custom/Makefile`, where you make one, holds targets of your own: the `Makefile` reads
it, so `make` runs them beside its own, and `make help` lists each one whose line carries a description after `## `,
as its own do.

## What the pull-request checks hold you to

`repo-checks` runs on every pull request, and `make checks` runs the same on your machine, or one of them by its
target (`make validate`, `make apps`, `make vendored`, `make secrets`):

- `tofu validate` on each root, your module with it;
- each app and each of your own apps built as Argo CD builds it, then held to the Kubernetes schemas in
  `.platform/schemas/` and the policy pack in `.platform/policy/`. Two of its rules, a provider's name and a storage
  class of your own, only warn on what you add; the rest refuse it;
- a secrets scan;
- the generated files' hashes, so an edited one fails, pointing here.

Each upgrade's pull request also says whether everything of yours still fits the new version.
