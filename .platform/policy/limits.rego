# [limits] Every container, init containers included, sets cpu and memory limits.
package platform.policy

deny contains msg if {
	some container in containers
	missing := [resource | some resource in ["cpu", "memory"]; not container.resources.limits[resource]]
	count(missing) > 0
	msg := sprintf("[limits] %s: container %s has no %s limit", [where, container.name, concat(" or ", missing)])
}
