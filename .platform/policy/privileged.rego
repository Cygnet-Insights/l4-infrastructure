# [privileged] No container runs privileged, but in the one sandbox a spec may ask for: a pod labelled
# platform/privileged: sandbox, of RuntimeClass sandbox, a virtual machine of its own, without its account's token.
package platform.policy

deny contains msg if {
	some container in containers
	container.securityContext.privileged == true
	not sandboxed
	msg := sprintf("[privileged] %s: container %s runs privileged", [where, container.name])
}

pod_labels := input.metadata.labels if input.kind == "Pod"

pod_labels := input.spec.template.metadata.labels if input.kind in controllers

pod_labels := input.spec.jobTemplate.spec.template.metadata.labels if input.kind == "CronJob"

sandboxed if {
	pod_labels["platform/privileged"] == "sandbox"
	pod_spec.runtimeClassName == "sandbox"
	pod_spec.automountServiceAccountToken == false
}
