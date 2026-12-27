#!/usr/bin/env python3
# Blocks Write, Edit and Bash tool calls that contain an AWS-style access key.
import json, re, sys
data = json.load(sys.stdin)
text = json.dumps(data.get("tool_input", {}))
if re.search(r"(AKIA|ASIA)[A-Z2-7]{16}", text):
    print("Blocked by secret hook: this change contains an AWS-style access key. "
          "Use a placeholder or a secret manager.", file=sys.stderr)
    sys.exit(2)
sys.exit(0)
