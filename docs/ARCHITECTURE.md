<!-- generated — edit in custom/, not here -->
# l4's platform

l4 runs its workloads on a Kubernetes cluster per environment, `prod` and `stg`, each kept in step with
this repository by Argo CD. Its support tier is business hours.

## The clusters

Each environment is a cluster from the `aws-eks` landing zone, at `us-east-1`: a managed control plane and
2 workers, at `small` in prod and `small` in stg. Each cluster has:

- a Gateway that serves its zone over HTTPS with certificates it renews itself, its DNS records kept as it routes;
- a secret store, which the workloads read through one store, written to by the data services, with their
  credentials, and by you, with the keys `docs/SETUP.md` asks for;
- storage classes `standard`, `fast` and `rwx`, an internal certificate authority, and a trust bundle
  every workload verifies the data services with;
- a login broker that signs people in for short-lived tokens.

What each costs a month, roughly, at the provider's list prices for `us-east-1` read on 2026-11-30
(the README's "What it costs, roughly" itemizes each and says what it leaves out):

- `prod`: about 232.07 USD
- `stg`: about 232.07 USD

## The data services

None: no workload here needs a database, a cache or an object store.

## The workloads

| Workload | What it does | Scales |
|---|---|---|
| `app` | serves `app.l4.example.com` and `app.stg.l4.example.com` | 2 to 4 copies on its CPU |
| `site` | serves `site.l4.example.com` and `site.stg.l4.example.com` | 1 copy |

Each runs without privileges, on a read-only filesystem, with its memory limited, and reaches nothing but its data
services, the cluster's DNS and its own namespace.

## The platform services

- **backup**, at its `standard` profile.
- **cost**, at its `standard` profile.
- **observability**, at its `standard` profile.
- **policy**, at its `standard` profile. Every workload is checked against the security floor, which warns in this profile.

## Delivery

CI builds, scans and signs the images it builds into `ghcr.io/cygnet-insights`, and records their software bill of materials; a
pull request here moves an environment to a new image, and Argo CD applies what this repository holds.
Infrastructure changes are pull requests too, checked before review and applied with OpenTofu.

## Access

People reach the clusters over l4's tailnet; l4 can remove anyone's access, its provider's
included, in minutes.

## What your infrastructure provider protects

AWS runs the clusters' control plane and its data centres. Kubernetes Secrets are encrypted at rest with a key of your
own in AWS KMS, rotated yearly; every node's disk, every volume and every managed database is encrypted at rest.
Between nodes, AWS's Nitro hardware encrypts traffic where both instances offer it, as the `standard` size's do and
the `small` size's don't, and not through a load balancer; the platform adds no encryption of its own there. AWS
publishes the SOC 2 and ISO 27001 reports covering its data centres, hardware and managed services in AWS Artifact:
those controls are AWS's, which you inherit by running here, not this platform's.
