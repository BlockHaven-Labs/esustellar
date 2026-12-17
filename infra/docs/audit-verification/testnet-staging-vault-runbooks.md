# Issue status check

Where each request is met. Based on reading the files; no Terraform, kustomize or script was run.

| Issue | Where | Status |
|---|---|---|
| #1627 | `environments/testnet/README.md`, `infra/README.md` | Stale pointers to `k8s/` removed |
| #1628 | `environments/staging/README.md` points at `infra/k8s/overlays/staging` | Met; Terraform version corrected |
| #1629 | `infra/secrets/vault/vault_bootstrap.sh` | Met |
| #1630 | `docs/runbooks/` | Met; index added |
