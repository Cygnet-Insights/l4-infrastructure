# [hostpath] Nothing mounts a path of the node itself: workloads keep to their own volumes.
package platform.policy

deny contains msg if {
	some volume in pod_spec.volumes
	volume.hostPath
	msg := sprintf("[hostpath] %s: volume %s mounts the node path %s", [where, volume.name, volume.hostPath.path])
}

deny contains msg if {
	input.kind == "PersistentVolume"
	input.spec.hostPath
	msg := sprintf("[hostpath] %s: the volume is the node path %s", [where, input.spec.hostPath.path])
}
