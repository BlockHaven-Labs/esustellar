# infra/scripts

This directory contains operational scripts used around deployment and incident
response. Run scripts from the repository root unless a script or runbook says
otherwise.

## Deploy and incident lifecycle

| Script | Purpose | Arguments and required inputs | When to run |
| --- | --- | --- | --- |
| `deploy/validate-env.sh [env-file]` | Validates the web frontend's required `NEXT_PUBLIC_*` contract variables. `--check-deployer-key [env-file]` also requires `DEPLOYER_SECRET_KEY`; `--deploy [env-file]` requires deploy secrets including `DEPLOYER_SECRET_KEY`, `STELLAR_RPC_URL`, `STELLAR_NETWORK_PASSPHRASE`, and `NEXTAUTH_SECRET`. `--infra-env PATH` delegates to `validate-infra-env.sh`. | Optional env file (default `apps/web/.env.local`). Flags: `--check-deployer-key`, `--deploy`, or `--infra-env PATH`. | Before a frontend or contract deployment, after configuration is populated and before deployment changes are applied. |
| `healthcheck.sh [options]` | Probes the web app, Horizon RPC, and optional monitoring endpoint. Exit codes are `0` healthy, `1` check failure, and `2` usage/configuration error. | No positional arguments. Optional: `--json`, `--quiet`, `--require NAME`, `--timeout SECS`, `--all-environments`, and `-h`. Single-target inputs default to `APP_URL`, `HORIZON_URL`, and optional `MONITORING_URL`; prefixed variables are used with `--all-environments`. | During release verification and in CI/probes after deployment; use `--require` when a normally optional check must run. |
| `smoke-test.sh [testnet\|mainnet]` | Performs post-deploy contract reachability/configuration smoke checks. | Optional network argument (default `testnet`). `NEXT_PUBLIC_REGISTRY_CONTRACT_ID` and `NEXT_PUBLIC_SAVINGS_CONTRACT_ID` must be set; `stellar` and its deployer key/configuration must be usable. | Immediately after a deployment, before declaring the release healthy. |
| `rollback/rollback.sh --network <testnet\|staging\|mainnet> [options]` | Restores application contract IDs and/or applies a saved Terraform plan for the selected network. | `--network` is required; `--target <app\|terraform\|all>` defaults to `app`. Optional `--dry-run`, `--plan FILE`, `--yes`, and `--skip-context-check`. Kubernetes context checks and required plan/data files apply as described by the script. | After failed smoke/health verification or another confirmed bad release, before further rollout activity. |
| `rotate-deployer-keypair.sh [testnet\|mainnet\|public]` | Generates and verifies a replacement Stellar deployer keypair, funds it as needed, retains the old key as `deployer-old`, and updates the local key names. | Optional network argument (default `testnet`). Run interactively with the Stellar CLI; operator confirmation is required. | On the key rotation schedule or immediately when compromise is suspected. Update `DEPLOYER_SECRET_KEY` in CI/CD afterward and commit the rotation-date update. |

The scripts' exit behavior and full options are also documented in their
`--help` text or source headers.

## Lifecycle order

A typical frontend/contract release uses `deploy/validate-env.sh` before rollout,
`smoke-test.sh` and `healthcheck.sh` after rollout, and `rollback/rollback.sh`
only when verification identifies a release that must be reverted. Key rotation
is a security operation rather than a deploy step: rotate and update CI/CD
credentials before the next deployment that should use the new key.

## Other operational scripts

| Script | Purpose | When to run |
| --- | --- | --- |
| `backup-verify.sh` | Downloads the most recent backup from S3 and verifies it isn't truncated/corrupted. | Independently of `backup-indexer.sh` (e.g. daily, shortly after the backup job runs) — not inline with upload. |
| `validate-infra-env.sh` | Validates the current shell environment against the variable names listed in `infra/secrets/templates/.env.example`. | Before running any script or deploy step that depends on infra secrets being present locally. |
| `validate-k8s-manifests.sh` | Builds every `infra/k8s` overlay with kustomize and checks the output against the Kubernetes schema with kubeconform. | Before applying k8s manifest changes; intended to be wired into CI once tool availability is confirmed there. |
| `check-secret-rotation.py` | Checks `infra/secrets/last-rotated.yml` against each secret's rotation policy and flags any that are overdue. | On a schedule (e.g. weekly CI job) to catch missed rotations. |
| `check-terraform-variable-docs.py` | Fails if any Terraform `variable` block lacks a top-level `description`. Runs as a pre-commit hook on `*.tf`; exits 0 when all are documented. | Enforced automatically on commit. Run by hand when adding a module or root. |
| `deploy/set-image-tag.sh <env> <tag-or-digest>` / `--check <env>` | Pins the `esustellar-web` image of an overlay to a release version, git SHA or digest (rejects `latest` and `*-latest`), or checks that an overlay is already pinned. | In the deploy job, before `kubectl apply`. Run `--check mainnet` as a gate. See `infra/k8s/README.md`. |
| `check-raw-secrets.py` | Fails if a plain Kubernetes `Secret` manifest holds any key beyond the non-sensitive placeholders. | Runs in the Secret Scanning workflow; run by hand after editing `k8s/config/*-secret.yaml`. |
| `render-configmap.sh <template.yaml> <rendered.yaml>` | Substitutes the three `NEXT_PUBLIC_*_CONTRACT_ID` placeholders in a ConfigMap template from environment variables; refuses incomplete substitution. Requires `envsubst`. | Before applying any mainnet/staging ConfigMap from `k8s/config/` — see `k8s/config/README.md`. |
| `check-terraform-versions.py` | Reports every Terraform root's CLI and provider pins and fails if the CLI constraint differs between roots or a shared provider (e.g. `hashicorp/aws`) is pinned differently. Roots with no `*.tf` are reported as skipped. | Before changing any `required_version`/provider block; enforced by `.github/workflows/terraform-version-alignment.yml` (#1308). |
| `validate-configmaps.sh [config-map-dir]` | Rejects ConfigMaps whose `NEXT_PUBLIC_*_CONTRACT_ID` values are empty or still contain the "MUST BE POPULATED" template text. Defaults to `k8s/config`. Requires `yq`. | Before applying any ConfigMap; especially important for the mainnet/staging templates, which intentionally ship empty placeholders. |
| `validate-configmaps.py [config-map-dir]` | Python equivalent of the above (requires PyYAML), used where `yq` is unavailable. | Same as `validate-configmaps.sh`; pick one in the deploy path. |
| `invalidate-cdn-cache.sh` | Invalidates the CloudFront cache for one distribution. | After a deploy, once `kubectl rollout status` reports completion — see `docs/deployment.md` §4a. |

## Adding a new script

Give it a one-line purpose comment at the top of the file (most scripts here
already do), and add a row to the appropriate table above describing its
purpose and when to run it.
