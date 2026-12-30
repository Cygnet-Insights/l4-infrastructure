# [image] Every container runs an image pinned by digest, and never the latest tag.
package platform.policy

latest(image) if {
	parts := split(split(image, "@")[0], "/")
	endswith(parts[count(parts) - 1], ":latest")
}

image_problem(image) := "is tagged latest" if latest(image)

image_problem(image) := "is not pinned by digest" if {
	not latest(image)
	not contains(image, "@sha256:")
}

deny contains msg if {
	some container in containers
	problem := image_problem(container.image)
	msg := sprintf("[image] %s: container %s runs %q, which %s", [where, container.name, container.image, problem])
}
