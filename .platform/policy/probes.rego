# [probes] Every container of a long-running controller has liveness and readiness probes.
package platform.policy

long_running := {"Deployment", "StatefulSet", "DaemonSet", "Rollout"}

deny contains msg if {
	input.kind in long_running
	some container in main_containers
	missing := [probe | some probe in ["liveness", "readiness"]; not container[sprintf("%sProbe", [probe])]]
	count(missing) > 0
	msg := sprintf("[probes] %s: container %s has no %s probe", [where, container.name, concat(" or ", missing)])
}
