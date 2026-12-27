# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
#
# Policies for dependency sources.
#   npm:  package-lock.json (lockfileVersion 2 or 3, which use the "packages" map)
#   pip:  pip configuration files in INI format (pip.conf / pip.ini)
# Run: conftest test package-lock.json
#      conftest test --parser ini pip.conf
package main

import rego.v1

# ---------------------------------------------------------------------------
# Approved sources. Replace with your organization's registries or proxy.
# Keep the trailing slash on npm prefixes so "https://registry.npmjs.org.evil.example" cannot match.
# ---------------------------------------------------------------------------
approved_npm_prefixes := {"https://registry.npmjs.org/"}

approved_pypi_indexes := {"https://pypi.org/simple"}

# ---------------------------------------------------------------------------
# npm: every resolved package comes from an approved registry
# ---------------------------------------------------------------------------
is_git_source(url) if startswith(url, "git+")

is_git_source(url) if startswith(url, "git:")

is_git_source(url) if startswith(url, "github:")

is_git_source(url) if contains(url, "codeload.github.com")

approved_npm_url(url) if {
	some prefix in approved_npm_prefixes
	startswith(url, prefix)
}

deny_git_dependency contains msg if {
	some path, pkg in input.packages
	is_git_source(pkg.resolved)
	msg := sprintf("%s is installed straight from Git (%s). Git sources skip the registry and its malware checks.", [path, pkg.resolved])
}

deny_unapproved_registry contains msg if {
	some path, pkg in input.packages
	not pkg.link == true # workspace links point at local folders, not a registry
	url := pkg.resolved
	not is_git_source(url)
	not approved_npm_url(url)
	msg := sprintf("%s resolves from an unapproved source: %s", [path, url])
}

# ---------------------------------------------------------------------------
# pip: no extra index, and the main index is an approved one
# ---------------------------------------------------------------------------
normalize_index(url) := trim_suffix(url, "/")

deny_extra_index_url contains msg if {
	some section, cfg in input
	is_object(cfg)
	extra := cfg["extra-index-url"]
	msg := sprintf("[%s] sets extra-index-url (%s). An extra index lets a same-named package from another source win.", [section, extra])
}

deny_unapproved_index_url contains msg if {
	some section, cfg in input
	is_object(cfg)
	url := cfg["index-url"]
	not normalize_index(url) in approved_pypi_indexes
	msg := sprintf("[%s] uses an unapproved index-url: %s", [section, url])
}
