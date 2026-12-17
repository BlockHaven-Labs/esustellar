# Issue status check

Where each request is met. Based on reading the files; no Terraform, kustomize or script was run.

| Issue | Where | Status |
|---|---|---|
| #1575 | `infra/monitoring/prometheus/kustomization.yaml` uses a local `balance-exporter.yaml` | Met |
| #1576 | `.github/CODEOWNERS`, `docs/branch-protection.md` | Met in files; the branch rule is a repository setting |
| #1577 | `modules/iam/main.tf` scoped secret statements; `infra/testnet/main.tf` execution role | Testnet role added |
| #1578 | `infra/k8s/keyops.yaml` | Egress rule corrected |
