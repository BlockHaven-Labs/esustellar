# Issue status check

Where each request is met. Based on reading the files; no Terraform, kustomize or script was run.

| Issue | Where | Status |
|---|---|---|
| #1635 | `modules/iam/main.tf` `KMSDecrypt` uses `var.kms_key_arn` | Met |
| #1636 | `CloudFrontInvalidation` and `ECSServiceDeploy` use input ARNs | Met; ECR push no longer falls back to `*` |
| #1637 | `modules/ecr/main.tf` lists `esustellar-web` and `balance-exporter` | Met; module is not instantiated |
| #1638 | `modules/cdn/main.tf` `allowed_methods` is GET/HEAD/OPTIONS | Met |
