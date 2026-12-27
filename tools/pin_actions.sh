#!/usr/bin/env bash
# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
#
# pin_actions.sh - pin every "uses: owner/repo@tag" line in the given workflow files to the full
# 40-character commit SHA of that tag, read live from the action's own repository with:
#     gh api repos/OWNER/REPO/commits/TAG --jq .sha
# The tag is kept as a version comment, for example:
#     uses: actions/checkout@<40 hex characters> # v7.0.1
# Lines that are already pinned to a full SHA, local actions (./...) and docker:// images are left alone.
# Usage:  tools/pin_actions.sh .github/workflows/ci.yml [more workflow files]
# Review the diff afterwards (git diff) and never type a SHA from memory, a blog or a fork.
set -euo pipefail

if [ "$#" -eq 0 ]; then
  echo "Usage: $0 WORKFLOW_FILE [WORKFLOW_FILE ...]" >&2
  exit 2
fi

for file in "$@"; do
  tmp="$(mktemp)"
  while IFS= read -r line || [ -n "$line" ]; do
    if [[ "$line" =~ ^([[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*)([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)(/[^@[:space:]]*)?@([^[:space:]#]+)(.*)$ ]]; then
      prefix="${BASH_REMATCH[1]}"; owner="${BASH_REMATCH[3]}"; repo="${BASH_REMATCH[4]}"
      path="${BASH_REMATCH[5]}"; ref="${BASH_REMATCH[6]}"
      if [[ "$ref" =~ ^[0-9a-f]{40}$ ]]; then
        printf '%s\n' "$line" >> "$tmp"; continue
      fi
      echo "gh api repos/$owner/$repo/commits/$ref --jq .sha"
      sha="$(gh api "repos/$owner/$repo/commits/$ref" --jq .sha 2>/dev/null || true)"
      if [ -z "$sha" ]; then
        # The REST docs spell a tag ref as tags/TAG_NAME; try that form if the short name fails.
        echo "gh api repos/$owner/$repo/commits/tags/$ref --jq .sha"
        sha="$(gh api "repos/$owner/$repo/commits/tags/$ref" --jq .sha 2>/dev/null || true)"
      fi
      if ! [[ "$sha" =~ ^[0-9a-f]{40}$ ]]; then
        echo "Could not resolve $owner/$repo@$ref" >&2; rm -f "$tmp"; exit 1
      fi
      echo "  $owner/$repo$path@$ref -> $sha"
      printf '%s%s/%s%s@%s # %s\n' "$prefix" "$owner" "$repo" "$path" "$sha" "$ref" >> "$tmp"
    else
      printf '%s\n' "$line" >> "$tmp"
    fi
  done < "$file"
  cat "$tmp" > "$file"; rm -f "$tmp"
done
