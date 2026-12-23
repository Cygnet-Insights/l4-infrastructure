# [store] An ExternalSecret reads only ClusterSecretStore platform, for its whole spec and every entry, and never
# generates a secret: credentials come from the store their service writes.
package platform.policy

entries contains entry if {
	some key in ["data", "dataFrom"]
	some entry in input.spec[key]
}

stores contains input.spec.secretStoreRef if input.spec.secretStoreRef

stores contains entry.sourceRef.storeRef if some entry in entries

store_name(ref) := sprintf("%s %q", [object.get(ref, "kind", "SecretStore"), object.get(ref, "name", "")])

deny contains msg if {
	input.kind == "ExternalSecret"
	some ref in stores
	not ref == {"kind": "ClusterSecretStore", "name": "platform"}
	msg := sprintf("[store] %s: reads %s; secrets come only from ClusterSecretStore platform", [where, store_name(ref)])
}

deny contains msg if {
	input.kind == "ExternalSecret"
	some entry in entries
	entry.sourceRef.generatorRef
	msg := sprintf("[store] %s: generates a secret; secrets come only from ClusterSecretStore platform", [where])
}
