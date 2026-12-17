# Issue status check

Where each request is met. Based on reading the files; no Terraform, kustomize or script was run.

| Issue | Where | Status |
|---|---|---|
| #1571 | `infra/scripts/healthcheck.sh` header: exit 0/1/2, readiness probe example | Met |
| #1572 | `infra/backups/README.md` restore procedure and drill | Documented; no drill recorded yet |
| #1573 | `infra/terraform/modules/storage/main.tf` (`aws_s3_bucket.backups`) | Met; doc path corrected |
| #1574 | `infra/monitoring/grafana/dashboards/README.md` | Met |
