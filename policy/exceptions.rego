# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
#
# Time-boxed exceptions.
# Conftest supports exceptions natively, but it has no expiry date. This file adds one:
#   - data/exceptions.yaml lists each exception with a rule name, a workflow name and an expiry date
#   - an exception applies only to the workflow it names and only until its date
#   - an expired exception, or one with a badly written date, fails the build
# Run with the data folder: conftest test --data data .github/workflows/
package main

import rego.v1

# The rule names listed in an exception are suffixes: "unpinned_action" exempts deny_unpinned_action.
exception contains rules if {
	some e in data.exceptions
	input.name == e.workflow
	valid_date(e.expires)
	not expired(e)
	rules := [e.rule]
}

valid_date(d) if regex.match(`^[0-9]{4}-[0-9]{2}-[0-9]{2}$`, d)

expiry_ns(e) := time.parse_rfc3339_ns(sprintf("%sT00:00:00Z", [e.expires]))

expired(e) if expiry_ns(e) <= time.now_ns()

deny_expired_exception contains msg if {
	some e in data.exceptions
	valid_date(e.expires)
	expired(e)
	msg := sprintf("Exception for rule '%s' on workflow '%s' expired on %s. Fix the finding or renew the exception with a new reason and date (owner: %s, ticket: %s).", [e.rule, e.workflow, e.expires, object.get(e, "owner", "not set"), object.get(e, "ticket", "not set")])
}

deny_invalid_exception contains msg if {
	some e in data.exceptions
	not valid_date(e.expires)
	msg := sprintf("Exception for rule '%s' has no valid expiry date (use YYYY-MM-DD in quotes).", [object.get(e, "rule", "not set")])
}
