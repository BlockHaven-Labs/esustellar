# Audit verification: DNS apex/wildcard, ECR guardrails, workload IAM roles and the RDS exception

For each issue below, this records the implemented behaviour and the safe limits
that were deliberately kept. Nothing was applied to AWS or a cluster.

## #1547: DNS apex and wildcard records

- **Resolution:** `modules/dns` creates the environment subdomain as before and
  now supports the apex host (`create_apex_record`) plus an opt-in wildcard
  alias (`create_wildcard_record`, `*.<apex>`). Mainnet enables the apex record
  to match `infra/k8s/overlays/mainnet/kustomization.yaml` (`esustellar.io`).
  Wildcards stay off by default until the Ingress and certificate cover them.
- **Evidence:** `infra/terraform/modules/dns/main.tf` (`apex_a`, `apex_aaaa`,
  `wildcard_a`, `wildcard_aaaa`), `infra/terraform/modules/dns/variables.tf`
  (`create_apex_record`, `apex_domain_name`, `create_wildcard_record`),
  `infra/terraform/modules/dns/outputs.tf` (`apex_fqdn`, `wildcard_fqdn`).
- **Status:** Satisfied in the module. No Terraform root currently instantiates
  this module, as documented in `infra/terraform/README.md`.

## #1548: ECR mutability and scanning defaults

- **Resolution:** `image_tag_mutability` defaults to `IMMUTABLE` and validation
  rejects `MUTABLE` for mainnet/production/prod/staging. `scan_on_push`
  defaults to `true` and validation rejects `false` in every environment.
- **Evidence:** `infra/terraform/modules/ecr/variables.tf`
  (`image_tag_mutability`, `scan_on_push`), `infra/terraform/modules/ecr/main.tf`.
- **Status:** Satisfied and now documented in `infra/terraform/README.md`.

## #1549: workload-specific IAM roles

- **Resolution:** The IAM module defines separate `event-indexer` and
  `balance-exporter` roles and exports their ARNs. The event indexer now has its
  own policy document limited to S3 read/write/list and KMS decrypt/data-key;
  it no longer inherits the shared task policy's delete permission. The balance
  exporter has no policy because it only reads public Horizon over HTTPS.
- **Evidence:** `infra/terraform/modules/iam/main.tf` (`event_indexer`,
  `event_indexer_permissions`, `balance_exporter`),
  `infra/terraform/modules/iam/outputs.tf`.
- **Status:** Satisfied. On Kubernetes these roles only apply where a workload
  explicitly opts into IRSA.

## #1550: no RDS Terraform module

- **Resolution:** This is an explicit, reviewed exception rather than an
  oversight. `DATABASE_URL` is externally provisioned and no running service
  reads it yet; the ownership, rotation and backup boundaries are documented,
  and the Terraform README now links the exception from the module table.
- **Evidence:** `infra/docs/database-provisioning.md`, `infra/terraform/README.md`,
  `infra/secrets/README.md` (`DATABASE_URL` row).
- **Status:** Satisfied as documented. Add `modules/rds` only when the criteria
  in `database-provisioning.md` are met; do not add a half-wired module.
