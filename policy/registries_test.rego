# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
#
# Unit tests for registries.rego and exceptions.rego. Run: conftest verify --policy policy
package main

import rego.v1

good_lock := {
	"name": "shop-frontend",
	"lockfileVersion": 3,
	"packages": {
		"": {"name": "shop-frontend", "version": "1.0.0"},
		"node_modules/left-pad": {"version": "1.3.0", "resolved": "https://registry.npmjs.org/left-pad/-/left-pad-1.3.0.tgz"},
		"packages/ui": {"version": "1.0.0"},
		"node_modules/ui": {"resolved": "packages/ui", "link": true},
	},
}

test_npm_registry_passes if {
	count(deny_unapproved_registry) == 0 with input as good_lock
	count(deny_git_dependency) == 0 with input as good_lock
}

test_unapproved_registry_denied if {
	lock := json.patch(good_lock, [{"op": "add", "path": "/packages/node_modules~1helper", "value": {"resolved": "https://registry.example.invalid/helper/-/helper-0.0.1.tgz"}}])
	count(deny_unapproved_registry) == 1 with input as lock
}

test_lookalike_registry_denied if {
	lock := json.patch(good_lock, [{"op": "add", "path": "/packages/node_modules~1helper", "value": {"resolved": "https://registry.npmjs.org.example.invalid/helper.tgz"}}])
	count(deny_unapproved_registry) == 1 with input as lock
}

test_git_dependency_denied if {
	lock := json.patch(good_lock, [{"op": "add", "path": "/packages/node_modules~1helper", "value": {"resolved": "git+ssh://git@github.com/example/helper.git#0123456"}}])
	count(deny_git_dependency) == 1 with input as lock
	count(deny_unapproved_registry) == 0 with input as lock
}

test_pip_default_index_passes if {
	count(deny_unapproved_index_url) == 0 with input as {"global": {"index-url": "https://pypi.org/simple/"}}
	count(deny_extra_index_url) == 0 with input as {"global": {"index-url": "https://pypi.org/simple/"}}
}

test_pip_extra_index_denied if {
	count(deny_extra_index_url) == 1 with input as {"global": {"extra-index-url": "https://packages.example.invalid/simple"}}
}

test_pip_unapproved_index_denied if {
	count(deny_unapproved_index_url) == 1 with input as {"install": {"index-url": "https://packages.example.invalid/simple"}}
}

# --- exceptions.rego -------------------------------------------------------
future_exception := {"rule": "unpinned_action", "workflow": "Legacy release", "reason": "test", "owner": "security-team", "ticket": "SEC-0001", "expires": "2099-12-31"}

past_exception := json.patch(future_exception, [{"op": "replace", "path": "/expires", "value": "2020-01-31"}])

test_active_exception_applies if {
	["unpinned_action"] in exception with input as {"name": "Legacy release", "jobs": {}} with data.exceptions as [future_exception]
}

test_exception_only_for_named_workflow if {
	count(exception) == 0 with input as {"name": "Other workflow", "jobs": {}} with data.exceptions as [future_exception]
}

test_expired_exception_fails_build if {
	count(exception) == 0 with input as {"name": "Legacy release", "jobs": {}} with data.exceptions as [past_exception]
	count(deny_expired_exception) == 1 with input as {"name": "Legacy release", "jobs": {}} with data.exceptions as [past_exception]
}

test_bad_date_fails_build if {
	bad := json.patch(future_exception, [{"op": "replace", "path": "/expires", "value": "31/12/2099"}])
	count(deny_invalid_exception) == 1 with input as {} with data.exceptions as [bad]
}
