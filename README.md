# devsecops-ai-lab: notes-api practice repository

> **Warning: deliberately insecure, for training only.** This repository contains planted
> security flaws ("training seeds") for the course *DevSecOps for AI-Assisted Development:
> Secure Code & CI/CD*. Do not deploy it, do not copy its workflows or code into real projects,
> and do not report the seeded flaws as vulnerabilities.

## What this repository is

`notes-api` is a small Python 3.12 FastAPI service that stores notes in SQLite. It also has a
tiny Node.js build step for a static front page, a Dockerfile, a pytest test suite and three
GitHub Actions workflows. It is the "course repository": in each lab you find a weakness, prove
it with a harmless canary, and then fix it with the controls taught in the course.

| Path | What it is |
| --- | --- |
| `app/main.py` | FastAPI routes: `/health`, `/notes`, `/notes/{id}`, `/notes/search` |
| `app/db.py` | SQLite storage with the standard library `sqlite3` module (contains a seed) |
| `tests/` | pytest tests (they pass on a fresh clone) |
| `requirements.txt` | App dependencies (contains a seed) |
| `requirements-dev.txt` | Test dependencies |
| `package.json`, `web/` | Front-end build step: `npm run build` writes `dist/index.html`. No dependencies, no install scripts |
| `Dockerfile` | Container image for the app |
| `.github/workflows/` | `ci.yml`, `pr-title-check.yml`, `ai-triage.yml` (all three contain seeds) |

Files that contain a planted flaw start with the comment `TRAINING SEED - deliberately insecure, do not copy`.

## Get your own copy (fork)

1. Sign in to GitHub and open https://github.com/vinaylabs27/devsecops-ai-lab
2. Select **Fork**, keep your account as the owner, and create the fork. Keep the repository public
   so the free security features are available.
3. In your fork, open the **Actions** tab and enable workflows. GitHub does not run workflows in a
   new fork until you do this.
4. Clone your fork (the labs use WSL 2 Ubuntu, but any Linux or macOS shell works):

   ```bash
   git clone https://github.com/<your-account>/devsecops-ai-lab.git ~/devsecops-ai-lab
   cd ~/devsecops-ai-lab
   ```

Work only in your own fork. Never test attacks against repositories you do not own.

## Run it locally

```bash
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
pytest -q
uvicorn app.main:app --reload       # then open http://127.0.0.1:8000/docs

npm ci && npm run build             # front-end build step (installs nothing)
docker build -t notes-api:local .   # optional container build
```

## Lab map

| Lab | What you do | Files you work with |
| --- | --- | --- |
| Fork the course repository and baseline its security posture | Turn on the free GitHub security features and record a baseline with Scorecard and zizmor | whole repository, `.github/workflows/` |
| Block a leaked secret at the hook, the commit and the push | Stop a fake test key with an agent hook, gitleaks and push protection | a new test file (fake key only) |
| Add CodeQL and a custom Opengrep rule | Catch the SQL injection an agent "wrote" | `app/db.py` |
| Break and fix a workflow: script injection through a pull request title | Exploit, then fix with environment variables, permissions, pinning and a lockfile | `.github/workflows/pr-title-check.yml` |
| Audit and block runner egress with Harden-Runner | Build an allowlist and switch to block mode | `.github/workflows/ci.yml` |
| Catch a hallucinated package | Existence-and-age check, dependency review and OSV-Scanner | `requirements.txt`, `package.json` |
| Generate an SBOM and gate on vulnerabilities with Syft and Grype | Find the vulnerable pinned package and fail the build on a threshold | `requirements.txt`, `Dockerfile` |
| Build a ruleset that stops an unreviewed agent pull request | Required checks, merge protection and CODEOWNERS | repository settings, new `CODEOWNERS` |
| Write Conftest policies | Reject unpinned actions, undeclared permissions, risky triggers and unapproved registries | `.github/workflows/` |
| Hijack a weak AI triage workflow with a canary, then harden it | Prompt injection through an issue, then the hardened pattern | `.github/workflows/ai-triage.yml` |
| Run Claude Code headless in a locked-down container job | Egress allowlist, read-only checkout, no long-lived cloud credentials | a new workflow |
| Attest build provenance and an SBOM, then verify in a deploy job | Artifact attestations and verification | `.github/workflows/ci.yml`, `Dockerfile` |
| Capstone: an agent-authored pull request through every gate | Every control from the course, end to end | whole repository |

## Canary values

Labs that prove an attack use only the fake value `CANARY-DSO-7F3A`, stored in your fork as the
repository secret `CANARY_TOKEN`. Never put a real credential in this repository.

`ai-triage.yml` is disabled by default: it runs only when you start it by hand from the Actions
tab. Delete it after the lab.

## License

MIT. See [LICENSE](LICENSE). Copyright (c) 2026 vinaylabs.com | Vinay.

GitHub, GitHub Actions and CodeQL are trademarks of GitHub, Inc. Docker is a trademark of Docker,
Inc. Python is a trademark of the Python Software Foundation. Node.js is a trademark of the OpenJS
Foundation. Claude and Claude Code are trademarks of Anthropic, PBC. This course and repository
are independent and are not affiliated with, sponsored or endorsed by any of these companies.
