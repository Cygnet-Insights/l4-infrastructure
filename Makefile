# generated — edit in custom/, not here
# The commands docs/SETUP.md and README.md describe, as targets; `make` alone lists them. A setup target runs
# SETUP.md's own steps through .platform/scripts/setup.sh, which prints each as it runs it, so every command is written
# once, in SETUP.md. Each target is a new bash session, as "In a later session" means a new shell, so one that applies
# first runs the steps it needs from there: its check, then bringing back the off-site key where this repository keeps
# one. A removal brings the key back alone, so a check of what a bring-up needs never holds a removal up. Nothing a
# target sets reaches your shell: export the values and secrets "Before you start" lists in your shell before running
# one. A step that is yours, in a browser or an editor, is printed for you to do. The checks are the ones every pull
# request runs, through .platform/scripts/checks.sh. Your own targets go in custom/Makefile, read where it exists.

ENVIRONMENTS := stg prod
ROOT ?= platform
FROM ?=
SETUP := .platform/scripts/setup.sh
CHECKS := .platform/scripts/checks.sh
RESOURCES := .platform/scripts/resources.sh
CHECK := "In a later session|Check everything again"
OFFSITE :=
OFFSITE += "In a later session|The off-site key"
LATER = $(CHECK) $(OFFSITE)
CREDENTIALS_cluster :=
CREDENTIALS_platform = "Bringing up \`$(ENV)\`|Its credentials"
inputs = $(foreach pair,$(INPUTS_$(ROOT)_$(ENV)),export $(subst =,=\$$,$(pair));)
known = $(if $(and $(filter 1,$(words $(ENV))),$(filter $(ENV),$(ENVIRONMENTS))),,$(error set ENV to one of: $(ENVIRONMENTS)))
root = $(if $(filter $(ROOT),cluster platform),,$(error set ROOT to cluster or platform))

.DEFAULT_GOAL := help
.PHONY: help check stores up gitops later links resources apply plan down unstore leftovers checks validate apps vendored secrets
.PHONY: rotate-offsite

help: ## List these targets and this repository's environments
	@awk -F ':.*## ' -v environments='$(ENVIRONMENTS)' '/^[A-Za-z0-9_-]+:.*## / { printf "  make %-10s %s\n", $$1, $$2 } END { print "ENV is one of: " environments }' $(MAKEFILE_LIST)

check: ## Check everything "Before you start" asks for, making nothing
	@$(SETUP) "Before you start"

stores: ## Make l4's stores, once, after the check passes
	@$(SETUP) "Before you start|Check everything" "Once for l4" --then "make up ENV=stg"

up: ## Bring up ENV, from step FROM if given, until GitOps starts; then merge what it prints, and make gitops
	@$(known)OFFSITE_NEW=yes $(SETUP) $(LATER) "Bringing up \`$(ENV)\`|$(FROM)..The merge, here" --then "once that merge is on main: make gitops ENV=$(ENV)"

gitops: ## Bring GitOps' merge here, apply ENV's platform again, and wait until everything runs
	@$(known)$(SETUP) "Bringing up \`$(ENV)\`|The merge, here" $(LATER) "Bringing up \`$(ENV)\`|Its credentials" "Bringing up \`$(ENV)\`|The platform again.."

later: ## Fetch every environment's credentials into your kubeconfig, and check a new shell is ready
	@$(SETUP) "In a later session"

links: ## Print ENV's addresses and its console's links, changing nothing
	@$(known)$(SETUP) "Bringing up \`$(ENV)\`|Your resources"

resources: ## Write ENV's addresses and console links into README.md's "Your resources", yours to keep and commit
	@$(known)$(RESOURCES) $(ENV)

apply: ## Apply ROOT (cluster or platform, the default) of ENV as its bring-up does, copying its state off-site
	@$(known)$(root)$(SETUP) $(LATER) $(CREDENTIALS_$(ROOT)) "Bringing up \`$(ENV)\`|The $(ROOT)"

plan: ## Plan ROOT (cluster or platform, the default) of ENV, changing nothing
	@$(known)$(root)$(SETUP) $(LATER) $(CREDENTIALS_$(ROOT)) --exec "$(inputs) tofu -chdir=tofu/envs/$(ENV)/$(ROOT) init -input=false && tofu -chdir=tofu/envs/$(ENV)/$(ROOT) plan"

down: ## Remove ENV, stopping first if its cluster can't be read; it runs again after a partial removal
	@$(known)$(SETUP) $(OFFSITE) "Removing \`$(ENV)\`|..GitOps off" --tolerant "Removing \`$(ENV)\`|GitOps off.." --then "once every environment is removed: make unstore"

unstore: ## Remove l4's stores once no root's state holds anything, then check nothing is left
	@$(SETUP) "Removing the stores|Every environment removed" --tolerant "Removing the stores|The stores and their keys.."

leftovers: ## Check nothing a removal should take is left, saying how to remove what is
	@$(SETUP) "Removing the stores|Check nothing is left"

rotate-offsite: ## Replace the off-site key every environment's backups write with; then apply each platform root
	@OFFSITE_ROTATE=yes $(SETUP) $(OFFSITE) --then "apply each environment's platform root, which hands its backups the new key:$(foreach env,$(ENVIRONMENTS), make apply ENV=$(env);)"

checks: ## Run every check a pull request runs
	@$(CHECKS) all

validate: ## Validate every OpenTofu root
	@$(CHECKS) validate

apps: ## Render every app, and check its objects against the schemas and the platform's policy
	@$(CHECKS) apps

vendored: ## Check that no generated file was edited
	@$(CHECKS) vendored

secrets: ## Check that no secret was ever committed
	@$(CHECKS) secrets

-include custom/Makefile
