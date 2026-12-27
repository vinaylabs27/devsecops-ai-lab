"""Container health check: exits 0 when notes-api answers on /health."""

import sys

import requests

URL = "http://127.0.0.1:8000/health"

try:
    response = requests.get(URL, timeout=3)
    sys.exit(0 if response.ok and response.json().get("status") == "ok" else 1)
except requests.RequestException:
    sys.exit(1)
