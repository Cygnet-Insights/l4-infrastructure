# [env] No literal env value carries a credential: a secret a workload needs reaches it only from the platform's
# secret store. The patterns are those platform.yaml's checks refuse, so a value refused there is refused here too.
package platform.policy

credential_name := `(?i)(PASSWORD|PASSWD|_PASS|SECRET|SECRET_KEY_BASE|TOKEN|_KEY|APIKEY|CREDENTIALS?)$`

public_key_name := `(?i)(PUBLIC|SITE|PUBLISHABLE|SORT|PARTITION|CACHE|PRIMARY)_KEY$`

credential_values := {
	"an AWS access key": `\b(AKIA|ASIA)[0-9A-Z]{16}\b`,
	"a GitHub token": `\b(gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,})`,
	"a Slack token": `\bxox[abposr]-[A-Za-z0-9-]{10,}`,
	"a Stripe key": `\b(sk|rk)_(live|test)_[A-Za-z0-9]{16,}`,
	"a Google API key": `\bAIza[0-9A-Za-z_-]{35}`,
	"a JSON web token": `\beyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+`,
	"a private key": `PRIVATE KEY-----`,
	"a password in a URL": `://[^/\s:@]+:[^/\s@]+@`,
	"a Slack webhook": `https://hooks\.slack\.com/services/[A-Za-z0-9/]+`,
	"a Discord webhook": `https://(discord|discordapp)\.com/api/webhooks/[0-9]+/[A-Za-z0-9_-]+`,
}

plain_setting(value) if lower(value) in {"true", "false"}

plain_setting(value) if regex.match(`^[0-9]{1,8}$`, value)

looks_like(variable) := sprintf("holds what looks like %s", [what]) if {
	matches := sort([what | some what, pattern in credential_values; regex.match(pattern, variable.value)])
	count(matches) > 0
	what := matches[0]
}

looks_like(variable) := "names a credential" if {
	not any_credential_value(variable.value)
	regex.match(credential_name, variable.name)
	not regex.match(public_key_name, variable.name)
	not plain_setting(variable.value)
}

any_credential_value(value) if {
	some pattern in credential_values
	regex.match(pattern, value)
}

deny contains msg if {
	some container in containers
	some variable in container.env
	is_string(variable.value)
	variable.value != ""
	problem := looks_like(variable)
	msg := sprintf(
		"[env] %s: container %s sets %s from a literal that %s; secrets come only from the platform store",
		[where, container.name, variable.name, problem],
	)
}
