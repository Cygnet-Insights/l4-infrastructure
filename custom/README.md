<!-- yours to edit — written once, never changed by an upgrade -->
# custom/

Everything here is yours: these files were made once, and an upgrade never changes them. `docs/CUSTOMIZING.md`
says how and when to use each, and an upgrade keeps it current.

- `tofu/envs/<env>/`: your module in each environment's platform root (`tofu/README.md`).
- `gitops/values/<app>.yaml`, then `gitops/envs/<env>/values/<app>.yaml`: values for an app, in every environment,
  then in one; the same for a platform service's release, as `<release>.yaml` (`gitops/README.md`).
- `gitops/patches/<app>/`, then `gitops/envs/<env>/patches/<app>/`: patches on an app, the same way.
- `gitops/apps/<name>/`: an app of your own, a kustomization, deployed to every environment as `custom-<name>`.
- `.github/workflows/custom-*.yml`, at the root: workflows of your own.
