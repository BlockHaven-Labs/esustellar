# Audit verification: Terraform workflow guards, bootstrap safeguards and remote state

For each issue below, this records the behaviour present in the repository and
the evidence supporting it. Nothing was applied to AWS and no Terraform state was
modified; this is a documentation audit of the committed configuration.

## #1643: plan/apply targets use explicit per-environment variable files

- **Resolution:** `infra/terraform/Makefile` has dedicated `plan-testnet`,
  `plan-staging` and `plan-mainnet` targets. Each initializes the matching S3
  backend with `backend/<env>.hcl` and runs
  `terraform plan -var-file=../../environments/<env>.tfvars -out=tfplan-<env>`.
  The corresponding `apply-<env>` targets refuse to run unless that saved plan
  file exists and then apply exactly that file, so an apply cannot silently pick
  up a different variable file or generate a fresh, unreviewed plan. Generic
  `make plan` / `make apply` dispatch through `ENV`, defaulting to `testnet`.
- **Evidence:** `infra/terraform/Makefile` (plan/apply targets and `test -f`
  guards), `infra/terraform/README.md` ("Apply" section).
- **Status:** Satisfied.

## #1644: bootstrap root is guarded against re-run and accidental destruction

- **Resolution:** The S3 bucket and DynamoDB lock table in `state-bootstrap/`
  both carry `lifecycle { prevent_destroy = true }`, so a destroy or replacement
  fails loudly instead of orphaning every downstream root's remote state. The
  bucket additionally has versioning, server-side encryption and a public-access
  block. `terraform.tfvars.example` pins the bucket and lock-table names and
  warns that they must match the downstream backend configuration.
- **Evidence:** `infra/terraform/state-bootstrap/main.tf`,
  `infra/terraform/state-bootstrap/terraform.tfvars.example`,
  `infra/terraform/state-bootstrap/README.md` ("Safeguards").
- **Caveat:** `prevent_destroy` only protects resources tracked in the bootstrap
  root's local state. The README documents that an empty state file makes
  Terraform plan creation again (which AWS rejects on duplicate names) and gives
  the `terraform import` recovery commands. This audit does not claim a live
  re-run was attempted.
- **Status:** Satisfied as a guarded workflow.

## #1645: bootstrap order relative to `backend-config.tf`

- **Resolution:** The bootstrap README states that this root has no `backend`
  block, so `terraform init` uses the local backend and writes
  `state-bootstrap/terraform.tfstate`. After the bucket and table exist, the
  shared root is configured through the live partial backend in `backend.tf`
  plus `backend/<env>.hcl` supplied at init time. It explicitly says there is no
  live `backend-config.tf`: `backend-config.tf.example` is only a template for
  new roots and is not compiled, which also avoids a duplicate-backend error.
  Optional migration of the bootstrap root itself with `-migrate-state` is
  documented as a separate, non-default step.
- **Evidence:** `infra/terraform/state-bootstrap/README.md` ("Bootstrap order",
  "After the bucket exists", "Optional migration of the bootstrap root"),
  `infra/terraform/backend.tf`, `infra/terraform/backend-config.tf.example`.
- **Status:** Satisfied.

## #1646: `infra/testnet` uses remote state, not local state

- **Resolution:** `infra/testnet/backend.tf` declares a partial S3 backend, and
  `infra/testnet/backend/testnet.hcl` supplies the bucket, region, encryption,
  DynamoDB lock table and the distinct key `infra/testnet/terraform.tfstate`.
  This root therefore does not default to local state. Its backend file now also
  shows the explicit init command so operators cannot mistake the partial block
  for an unconfigured backend.
- **Evidence:** `infra/testnet/backend.tf`, `infra/testnet/backend/testnet.hcl`,
  `infra/docs/terraform-state.md` (root/backend/key map).
- **Status:** Satisfied by inspection. AWS-side state contents were not read.
