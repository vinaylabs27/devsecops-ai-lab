# Canary key drill 2026-12-27 (SIMULATED: fake key, never valid)

Key: access key ID ending UILS (fake canary, AWS format)

- Leak introduced: 11:08
- Agent hook: test blocked at 11:00
- pre-commit gitleaks: blocked at 11:08 (then skipped with --no-verify)
- Push protection: blocked at 11:09

1. Revoke at provider - simulated - owner: cloud admin - target: 15 min
2. Issue replacement - simulated - owner: service owner - target: 30 min
3. Update every consumer (CI secrets, env files) - simulated - target: 1 h
4. Prove the old key fails - simulated - target: 5 min
5. Search provider logs since the leak - simulated - target: 1 h
6. Clean history (only after 1-5) - done locally with git reset --soft

Order: rotate first, investigate second, tidy third.
