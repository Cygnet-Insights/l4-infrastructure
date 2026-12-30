# [egress] Every egress rule names where it goes: a NetworkPolicy rule without a destination reaches its ports, or
# every port, on any address, and so does a CiliumNetworkPolicy rule with none, or one toward the world entity. Each
# workload's policy names the destination of each service it uses, that service's pods or the zone's data network;
# its egress hosts are any address but the zone's own ranges, or names Cilium learns through DNS; and your own egress
# names the address it calls in an ipBlock (docs/CUSTOMIZING.md).
package platform.policy

deny contains msg if {
	input.kind == "NetworkPolicy"
	some index, rule in input.spec.egress
	count(object.get(rule, "to", [])) == 0
	msg := sprintf("[egress] %s: egress rule %d opens %s to any address; name where it goes", [where, index, reach(rule)])
}

deny contains msg if {
	input.kind == "CiliumNetworkPolicy"
	some index, rule in object.get(input.spec, "egress", [])
	not named(rule)
	msg := sprintf("[egress] %s: egress rule %d opens %s to any address; name where it goes", [where, index, cilium(rule)])
}

reach(rule) := sprintf("ports %s", [concat(", ", [sprintf("%v", [port.port]) | some port in rule.ports])]) if {
	count(object.get(rule, "ports", [])) > 0
}

reach(rule) := "every port" if count(object.get(rule, "ports", [])) == 0

destinations := {"toEndpoints", "toFQDNs", "toCIDR", "toCIDRSet", "toServices", "toGroups"}

named(rule) if {
	some key in destinations
	count(object.get(rule, key, [])) > 0
}

named(rule) if {
	count(object.get(rule, "toEntities", [])) > 0
	every entity in rule.toEntities {
		not entity in {"world", "all"}
	}
}

cilium(rule) := sprintf("ports %s", [concat(", ", ports)]) if {
	ports := [sprintf("%v", [port.port]) | some group in object.get(rule, "toPorts", []); some port in group.ports]
	count(ports) > 0
}

cilium(rule) := "every port" if {
	count([port | some group in object.get(rule, "toPorts", []); some port in group.ports]) == 0
}
