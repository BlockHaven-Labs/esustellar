# Issue status check

Where each request is met. Based on reading the files; no Terraform, kustomize or script was run.

| Issue | Where | Status |
|---|---|---|
| #1623 | `k8s/README.md` (deprecated, with the gaps that block deletion) | Archived in docs, not deleted |
| #1624 | `monitoring/README.md`, `k8s/monitoring/README.md` | Archived in docs; unused `terraform.mjs` removed; Loki/Promtail manifests not moved |
| #1625 | `infra/README.md` canonical table, `infra/docs/terraform-state.md` | Separate roots documented, not merged |
| #1626 | `infra/testnet/main.tf` uses `../terraform/modules` | Met; wrong network passphrase fixed |
