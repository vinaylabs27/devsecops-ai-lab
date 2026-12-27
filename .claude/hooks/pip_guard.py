#!/usr/bin/env python3
# (c) 2026 vinaylabs.com | Vinay | Licensed to enrolled Udemy students for personal study only | Not for redistribution or reuse in other courses or videos
# Contains AI-assisted content; review before use.
"""Claude Code PreToolUse hook for the Bash tool.

Before the agent runs a pip install, check every named package with tools/check_packages.py.
Exit code 2 blocks the tool call; the text on stderr is sent back to Claude as the reason.
Any other command is allowed through unchanged (exit 0).
"""
import json
import os
import shlex
import subprocess
import sys

SHELL_BREAKS = {"&&", "||", ";", "|", "&"}

event = json.load(sys.stdin)
command = event.get("tool_input", {}).get("command", "")

try:
    words = shlex.split(command)
except ValueError:
    words = command.split()

# Find "pip install", "pip3 install" or "python3 -m pip install" anywhere in the command.
packages, requirement_files = [], []
for i, word in enumerate(words):
    if os.path.basename(word) in ("pip", "pip3") or (word == "pip" and i > 0 and words[i - 1] == "-m"):
        if i + 1 < len(words) and words[i + 1] == "install":
            j = i + 2
            while j < len(words) and words[j] not in SHELL_BREAKS:
                arg = words[j]
                if arg in ("-r", "--requirement") and j + 1 < len(words):
                    requirement_files.append(words[j + 1])
                    j += 2
                    continue
                if not arg.startswith("-") and "/" not in arg and not arg.endswith(".txt"):
                    packages.append(arg)
                j += 1

if not packages and not requirement_files:
    sys.exit(0)  # not a pip install: nothing to check

project = os.environ.get("CLAUDE_PROJECT_DIR", ".")
checker = os.path.join(project, "tools", "check_packages.py")
args = [sys.executable, checker]
if packages:
    args += ["--ecosystem", "pypi", *packages]
for path in requirement_files:
    args += ["--requirements", path]

result = subprocess.run(args, capture_output=True, text=True, cwd=project)
if result.returncode != 0:
    # Fail closed: a missing package, a too-new package or a failed lookup all block the install.
    print("Blocked by the package existence check:\n" + result.stdout + result.stderr, file=sys.stderr)
    sys.exit(2)
sys.exit(0)
