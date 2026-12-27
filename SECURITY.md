# Security note

This repository is **deliberately insecure**. It is the practice app for the course
*DevSecOps for AI-Assisted Development: Secure Code & CI/CD* and contains planted flaws
("training seeds") that the labs find and fix:

- script injection through a pull request title in a workflow
- a CI workflow with write-all permissions, tag-pinned actions and no egress control
- SQL injection in the notes search function
- a weak AI issue-triage workflow (disabled by default, canary values only)
- a dependency pinned to a release with a published advisory
- no secret scanning, push protection, Dependabot, CodeQL, rulesets or CODEOWNERS at the start

Please do **not** report these as vulnerabilities, and do not deploy this code or copy it into
other projects.

## Rules for students

- Work only in your own fork. Never test an attack against a repository you do not own.
- Use only the fake canary value `CANARY-DSO-7F3A`. Never store a real credential here.
- Keep `ai-triage.yml` on manual start only, and delete it when the lab is done.

## Something that is not a seed?

If you find a problem that is not one of the seeds above (for example, something that could harm
a student who forks this repository), please use the Q&A of the course or the contact details on
vinaylabs.com. Do not open a public issue with exploit details.
