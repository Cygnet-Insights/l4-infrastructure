<!-- yours to edit — written once, never changed by an upgrade -->
# custom/gitops/

What runs on the clusters, adjusted by you, each in every environment and then in one (`envs/<env>/`):

- `values/<app>.yaml`: values for an app, any key its chart's `values.schema.json` takes; the same for a platform
  service's release, `values/<release>.yaml`, which you create when you need it.
- `patches/<app>/kustomization.yaml`: a kustomize Component applied to an app after its chart renders.
- `apps/<name>/`: an app of your own, a kustomization, deployed as Argo CD's Application `custom-<name>`.

Keep the generated `values/` and `patches/` files, empty or not: each app's build reads them. Never a Secret here: an
app's own secrets live in the secret store and reach it through an ExternalSecret. `docs/CUSTOMIZING.md`
says which kinds are allowed, how secrets and egress work, and what the checks refuse.
