<!-- yours to edit — written once, never changed by an upgrade -->
# custom/tofu/

`envs/<env>/` is a module the environment's platform root calls, `tofu/envs/<env>/platform/`: put extra infrastructure
there, and it is planned and applied with that root, in its state, with its providers. It reads what the platform
gives as `var.platform`, the platform root's outputs; name each one you read in the variable's type, so an upgrade
that stops giving it fails at `tofu validate`, before anything applies.

What changes the cluster itself, its size, nodes or site, comes from `platform.yaml`, not from here.
`docs/CUSTOMIZING.md` has the details and an example.
