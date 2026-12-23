# [storage] A volume claim names one of the platform's StorageClasses, standard, fast or rwx. A warn rule: your own
# content under custom/ may name a class of its own, while everything generated holds to it.
package platform.policy

canonical_classes := {"standard", "fast", "rwx"}

claims contains ["the claim", input.spec] if input.kind == "PersistentVolumeClaim"

claims contains [sprintf("claim template %s", [claim.metadata.name]), claim.spec] if {
	input.kind == "StatefulSet"
	some claim in input.spec.volumeClaimTemplates
}

claims contains [sprintf("ephemeral volume %s", [volume.name]), volume.ephemeral.volumeClaimTemplate.spec] if {
	some volume in pod_spec.volumes
}

class_text("") := "no StorageClass"

class_text(class) := sprintf("StorageClass %q", [class]) if class != ""

warn contains msg if {
	some [what, spec] in claims
	class := object.get(spec, "storageClassName", "")
	not class in canonical_classes
	msg := sprintf("[storage] %s: %s asks for %s; only standard, fast and rwx exist", [where, what, class_text(class)])
}
