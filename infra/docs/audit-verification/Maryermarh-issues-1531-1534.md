# Audit verification: workload cost visibility, pre-commit and infrastructure coverage/runbooks

For each issue below, this records the implementation found on the current
`main` baseline and the small corrections made where an existing hook or
workflow could not run as documented. Nothing was deployed and CI was not run.

## #1531: Kubernetes workload cost estimation alongside Infracost

- **Resolution:** `.github/workflows/infracost.yml` includes the advisory
  `k8s-workload-cost` job. It runs `scripts/k8s-cost-estimate.sh`, which reads
  request/limit values from `infra/k8s/base/deployment.yaml` and replica counts
  (mainnet 3, staging 2, testnet 1) from the overlays, applies configurable
  on-demand EKS/Fargate reference prices, and emits per-environment and total
  monthly ranges. Its Markdown is written to the step summary and posted as a
  sticky PR comment.
- **Correction made:** the PR-comment step interpolated the multiline report
  directly into a JavaScript template literal (`\`${{ steps.k8s_cost.outputs.report }}\``).
  The report contains Markdown backticks, so that substitution broke the
  script; it also passed PR-branch output directly into executable script
  source. The step now passes the report through the `REPORT` environment
  variable and reads it with `process.env.REPORT`.
- **Evidence:** `.github/workflows/infracost.yml`, `scripts/k8s-cost-estimate.sh`.
- **Status:** Satisfied.

## #1532: pre-commit hooks for infra file types

- **Resolution:** `.pre-commit-config.yaml` includes `check-yaml` and
  `yamllint` (`files: \.(yaml|yml)$` with line-length/document-start/truthy
  rules relaxed for the existing tree), `terraform.fmt -check -recursive` for
  `*.tf`, Terraform variable-description validation, and `detect-secrets`.
- **Correction made:** the `detect-secrets` hook passed
  `--baseline .secrets.baseline`, but that baseline file does not exist in the
  repository, so the hook could not run. Removed the dangling baseline
  argument so staged-file scanning runs without a missing file dependency.
- **Evidence:** `.pre-commit-config.yaml`, `infra/scripts/check-terraform-variable-docs.py`,
  `infra/k8s/overlays/testnet/kustomization.yaml` (replica/settings that
  yamllint and check-yaml cover).
- **Status:** Satisfied.

## #1533: contract-to-infrastructure coverage mapping

- **Resolution:** `docs/contract-specs/infra-coverage.md` maps all 12 contract
  directories under `contracts/` to ECR repository status, artifact type,
  monitoring/dashboard coverage, dedicated alerts and a gap note. It also calls
  out the contract-specific monitoring gaps and the declared-but-unused ECR
  repositories rather than implying coverage. All 12 current contract
  directories appear in the table, including `integration_tests` as a test
  harness.
- **Evidence:** `docs/contract-specs/infra-coverage.md`, `contracts/`.
- **Status:** Satisfied.

## #1534: dual-manifest-tree incident response runbook

- **Resolution:** `docs/runbooks/dual-manifest-tree-incident.md` documents the
  real overlap between `infra/k8s/` and top-level `k8s/`: detection signals,
  diagnosis of Deployments/Services/ConfigMaps and ownership labels,
  last-applied configuration inspection, backup, declaring the canonical
  overlay as source of truth, scaling/deleting the duplicate Deployment,
  converging and verifying with `kubectl diff`, rollout status and image
  reference validation. It also records the prevention steps until the legacy
  tree is removed.
- **Evidence:** `docs/runbooks/dual-manifest-tree-incident.md`,
  `infra/k8s/base/deployment.yaml`, `k8s/README.md`.
- **Status:** Satisfied.
