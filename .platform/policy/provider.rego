# [provider] No provider identifier in what runs on the cluster, in any key or value: identity and storage are wired
# below the charts, by the landing zone and its components, so a provider string here is a portability break. A
# container's image is exempt: an image from a cloud registry is yours to bring, and Kyverno's repository allowlist
# governs where images come from. So is a host your platform.yaml declares a cloud provider's own service an app calls
# (provider: true): its exact name, in a CiliumNetworkPolicy labelled platform/egress: provider, and nothing else in
# that policy. A warn rule: your own content under custom/ may name a provider, while everything generated holds to
# it. GKE's ServiceAccount annotation and workload pool, Entra Workload ID's label and annotation, and the hosts of
# each cloud's identity, secret and storage services count. storage.googleapis.com does not: an off-site store
# reached through Cloud Storage's S3 API names it, as that store's configuration, not the cluster's provider.
package platform.policy

provider_strings := [
	"arn:aws:", ".amazonaws.com", "eks.amazonaws.com/",
	"cloud.google.com/", "gke-", "iam.gke.io/", ".svc.id.goog", "iam.googleapis.com", "secretmanager.googleapis.com",
	"azure.com/", "azure.workload.identity/", ".vault.azure.net", ".core.windows.net", ".azmk8s.io",
	"login.microsoftonline.com",
]

container_lists := {"containers", "initContainers", "ephemeralContainers"}

texts contains value if {
	walk(input, [path, value])
	is_string(value)
	not container_image(path)
	not declared_host(path)
}

texts contains key if {
	walk(input, [path, _])
	count(path) > 0
	key := path[count(path) - 1]
	is_string(key)
}

container_image(path) if {
	count(path) >= 3
	path[count(path) - 1] == "image"
	path[count(path) - 3] in container_lists
}

declared_host(path) if {
	input.kind == "CiliumNetworkPolicy"
	input.metadata.labels["platform/egress"] == "provider"
	count(path) == 6
	path[0] == "spec"
	path[1] == "egress"
	path[3] == "toFQDNs"
	path[5] == "matchName"
}

warn contains msg if {
	some text in texts
	found := [needle | some needle in provider_strings; contains(text, needle)]
	count(found) > 0
	msg := sprintf("[provider] %s: %q names a provider (%s)", [where, text, concat(", ", found)])
}
