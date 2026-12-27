# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
#
# Policies for GitHub Actions workflow files (.github/workflows/*.yml).
# Run: conftest test .github/workflows/
package main

import rego.v1

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

# A workflow file is any input with a "jobs" map.
is_workflow if is_object(input.jobs)

# Some YAML parsers read the bare key "on" as the boolean true (YAML 1.1),
# which then appears as the string key "true". Accept both spellings.
workflow_on := v if {
	v := input.on
} else := v if {
	v := input["true"]
}

# Trigger names, whether "on" is a string, a list or a map.
triggers contains t if {
	is_string(workflow_on)
	t := workflow_on
}

triggers contains t if {
	is_array(workflow_on)
	some t in workflow_on
}

triggers contains t if {
	is_object(workflow_on)
	some t, _ in workflow_on
}

# Every "uses:" value: steps (actions) and jobs (reusable workflows).
action_refs contains ref if {
	some _, job in input.jobs
	some step in job.steps
	ref := step.uses
}

action_refs contains ref if {
	some _, job in input.jobs
	ref := job.uses
}

# Local actions and reusable workflows in the same repository are fine.
pinned(ref) if startswith(ref, "./")

# Docker images must be pinned by digest.
pinned(ref) if {
	startswith(ref, "docker://")
	regex.match(`@sha256:[0-9a-f]{64}$`, ref)
}

# Everything else must end in a full 40-character commit SHA.
pinned(ref) if {
	not startswith(ref, "./")
	not startswith(ref, "docker://")
	regex.match(`^[^@]+@[0-9a-f]{40}$`, ref)
}

has_key(obj, key) if key in object.keys(obj)

# ---------------------------------------------------------------------------
# Rule 1: every action and reusable workflow is pinned to a full commit SHA
# ---------------------------------------------------------------------------
deny_unpinned_action contains msg if {
	is_workflow
	some ref in action_refs
	not pinned(ref)
	msg := sprintf("Action not pinned to a full commit SHA: %s", [ref])
}

# ---------------------------------------------------------------------------
# Rule 2: the workflow declares a top-level permissions block,
#         and nothing asks for write-all
# ---------------------------------------------------------------------------
deny_missing_permissions contains msg if {
	is_workflow
	not has_key(input, "permissions")
	msg := "Workflow has no top-level permissions block. Add one (for example contents: read) and raise scopes per job."
}

deny_write_all contains msg if {
	is_workflow
	input.permissions == "write-all"
	msg := "Workflow grants write-all permissions at the top level."
}

deny_write_all contains msg if {
	is_workflow
	some name, job in input.jobs
	job.permissions == "write-all"
	msg := sprintf("Job '%s' grants write-all permissions.", [name])
}

# ---------------------------------------------------------------------------
# Rule 3: no pull_request_target workflow checks out the pull request's head
# ---------------------------------------------------------------------------
untrusted_ref(ref) if contains(ref, "github.event.pull_request.head")

untrusted_ref(ref) if contains(ref, "github.head_ref")

untrusted_ref(ref) if contains(ref, "refs/pull/")

deny_prt_head_checkout contains msg if {
	is_workflow
	"pull_request_target" in triggers
	some name, job in input.jobs
	some step in job.steps
	startswith(step.uses, "actions/checkout@")
	ref := step["with"].ref
	untrusted_ref(ref)
	msg := sprintf("Job '%s' runs on pull_request_target and checks out untrusted pull request code (ref: %s).", [name, ref])
}

# Any use of pull_request_target is reported. Change warn_ to deny_ to ban the trigger outright,
# which is the stricter rule taught in the lecture.
warn_pull_request_target contains msg if {
	is_workflow
	"pull_request_target" in triggers
	msg := "Workflow uses pull_request_target. Blocked by default in public repositories since 2 Dec 2026 unless an event policy allows it. Confirm the exception is reviewed."
}

# ---------------------------------------------------------------------------
# Extra (warning only): untrusted event text expanded inside a run script
# ---------------------------------------------------------------------------
untrusted_expression := `\$\{\{\s*github\.(head_ref|event\.(issue\.(title|body)|pull_request\.(title|body|head\.ref)|comment\.body|review\.body|head_commit\.message))`

warn_untrusted_input_in_run contains msg if {
	is_workflow
	some name, job in input.jobs
	some step in job.steps
	regex.match(untrusted_expression, step.run)
	msg := sprintf("Job '%s' expands untrusted event text inside run:. Pass it through env: and quote the variable.", [name])
}

# ---------------------------------------------------------------------------
# Rule: never switch off checkout's fork protection (actions/checkout v7,
# backported 20 Jul 2026). allow-unsafe-pr-checkout: true is a finding.
# ---------------------------------------------------------------------------
deny_unsafe_pr_checkout contains msg if {
	is_workflow
	some name, job in input.jobs
	some step in job.steps
	startswith(step.uses, "actions/checkout@")
	v := step["with"]["allow-unsafe-pr-checkout"]
	lower(sprintf("%v", [v])) == "true"
	msg := sprintf("Job %s turns off checkout's fork protection (allow-unsafe-pr-checkout: true)", [name])
}
