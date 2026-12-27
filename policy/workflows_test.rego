# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
#
# Unit tests for workflows.rego. Run: conftest verify --policy policy
# The SHA below is a made-up placeholder for testing only. It is not a real release.
package main

import rego.v1

fake_sha := "0123456789abcdef0123456789abcdef01234567"

good_workflow := {
	"name": "CI",
	"on": {"pull_request": {"branches": ["main"]}},
	"permissions": {"contents": "read"},
	"jobs": {"test": {
		"runs-on": "ubuntu-latest",
		"steps": [
			{"uses": sprintf("actions/checkout@%s", [fake_sha]), "with": {"persist-credentials": false}},
			{"uses": "./.github/actions/local-setup"},
			{"run": "make test"},
		],
	}},
}

# --- Rule 1: pinning -------------------------------------------------------
test_pinned_workflow_passes if {
	count(deny_unpinned_action) == 0 with input as good_workflow
}

test_tag_reference_denied if {
	wf := json.patch(good_workflow, [{"op": "replace", "path": "/jobs/test/steps/0/uses", "value": "actions/checkout@v4"}])
	count(deny_unpinned_action) == 1 with input as wf
}

test_branch_reference_denied if {
	wf := json.patch(good_workflow, [{"op": "replace", "path": "/jobs/test/steps/0/uses", "value": "some-owner/some-action@main"}])
	count(deny_unpinned_action) == 1 with input as wf
}

test_short_sha_denied if {
	wf := json.patch(good_workflow, [{"op": "replace", "path": "/jobs/test/steps/0/uses", "value": "actions/checkout@0123456"}])
	count(deny_unpinned_action) == 1 with input as wf
}

test_reusable_workflow_tag_denied if {
	wf := json.patch(good_workflow, [{"op": "add", "path": "/jobs/scan", "value": {"uses": "some-owner/some-repo/.github/workflows/scan.yml@v2"}}])
	count(deny_unpinned_action) == 1 with input as wf
}

test_docker_without_digest_denied if {
	wf := json.patch(good_workflow, [{"op": "replace", "path": "/jobs/test/steps/0/uses", "value": "docker://alpine:3"}])
	count(deny_unpinned_action) == 1 with input as wf
}

# --- Rule 2: permissions ---------------------------------------------------
test_permissions_present_passes if {
	count(deny_missing_permissions) == 0 with input as good_workflow
}

test_missing_permissions_denied if {
	wf := json.patch(good_workflow, [{"op": "remove", "path": "/permissions"}])
	count(deny_missing_permissions) == 1 with input as wf
}

test_write_all_denied if {
	wf := json.patch(good_workflow, [{"op": "replace", "path": "/permissions", "value": "write-all"}])
	count(deny_write_all) == 1 with input as wf
}

test_on_parsed_as_true_still_works if {
	wf := json.patch(good_workflow, [
		{"op": "add", "path": "/true", "value": {"pull_request_target": {}}},
		{"op": "remove", "path": "/on"},
	])
	"pull_request_target" in triggers with input as wf
}

# --- Rule 3: pull_request_target with head checkout ------------------------
prt_head_checkout := {
	"name": "Risky",
	"on": {"pull_request_target": {"types": ["opened"]}},
	"permissions": {"contents": "read"},
	"jobs": {"build": {
		"runs-on": "ubuntu-latest",
		"steps": [{
			"uses": sprintf("actions/checkout@%s", [fake_sha]),
			"with": {"ref": "${{ github.event.pull_request.head.sha }}"},
		}],
	}},
}

test_prt_head_checkout_denied if {
	count(deny_prt_head_checkout) == 1 with input as prt_head_checkout
}

test_prt_without_head_checkout_only_warns if {
	wf := json.patch(prt_head_checkout, [{"op": "remove", "path": "/jobs/build/steps/0/with"}])
	count(deny_prt_head_checkout) == 0 with input as wf
	count(warn_pull_request_target) == 1 with input as wf
}

test_pull_request_trigger_not_flagged if {
	count(deny_prt_head_checkout) == 0 with input as good_workflow
	count(warn_pull_request_target) == 0 with input as good_workflow
}

# --- Extra: untrusted text in run ------------------------------------------
test_title_in_run_warns if {
	wf := json.patch(good_workflow, [{"op": "replace", "path": "/jobs/test/steps/2/run", "value": "echo \"${{ github.event.pull_request.title }}\""}])
	count(warn_untrusted_input_in_run) == 1 with input as wf
}

test_env_variable_pattern_passes if {
	count(warn_untrusted_input_in_run) == 0 with input as good_workflow
}

# --- Extra: checkout fork-protection opt-out --------------------------------
test_unsafe_pr_checkout_denied if {
	wf := json.patch(prt_head_checkout, [{"op": "add", "path": "/jobs/build/steps/0/with/allow-unsafe-pr-checkout", "value": true}])
	count(deny_unsafe_pr_checkout) == 1 with input as wf
}

test_safe_checkout_not_flagged if {
	count(deny_unsafe_pr_checkout) == 0 with input as good_workflow
	count(deny_unsafe_pr_checkout) == 0 with input as prt_head_checkout
}
