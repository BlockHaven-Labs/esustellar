# Issue status check

Where each request is met. Based on reading the files; no Terraform, kustomize or script was run.

| Issue | Where | Status |
|---|---|---|
| #1579 | Every `variable` block in the tracked `*.tf` files has a `description`; `infra/scripts/check-terraform-variable-docs.py` | Met |
| #1580 | `infra/monitoring/ecs/README.md`, `infra/testnet/main.tf` (`containerInsights`) | README corrected |
| #1581 | Top of `infra/README.md` | Met; testnet ECS now mentioned |
| #1617 | `infra/secrets/last-rotated.yml` | **Not done**: needs someone with the credentials to rotate, then update the date |
