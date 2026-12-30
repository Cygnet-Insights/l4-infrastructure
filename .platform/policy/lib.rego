# The policy pack's shared view of a manifest: where a kind keeps its pod spec, the containers in it, and how a
# message names the object it denies, Kind/name in namespace. A canary's Rollout keeps its pod template where a
# Deployment does, so every rule holds it as it holds one.
package platform.policy

controllers := {"Deployment", "StatefulSet", "DaemonSet", "ReplicaSet", "Job", "Rollout"}

pod_spec := input.spec if input.kind == "Pod"

pod_spec := input.spec.template.spec if input.kind in controllers

pod_spec := input.spec.jobTemplate.spec.template.spec if input.kind == "CronJob"

main_containers contains container if some container in pod_spec.containers

containers contains container if some container in main_containers

containers contains container if some container in pod_spec.initContainers

where := sprintf("%s/%s in %s", [input.kind, input.metadata.name, input.metadata.namespace]) if input.metadata.namespace

where := sprintf("%s/%s", [input.kind, input.metadata.name]) if not input.metadata.namespace
