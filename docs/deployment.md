# Deployment & Scripts Process

## Overview
# Reference: Issue #536
```
Developer Push → GitHub Actions → Build → Deploy → Smoke Test → Log Archiving
```

## Prerequisite: Terraform Remote State

Before deploying infrastructure with Terraform, bootstrap the remote state backend:
```bash
cd infra/terraform/state-bootstrap
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your AWS region and bucket name
terraform init
terraform apply
```

This creates an S3 bucket (with versioning and encryption) and a DynamoDB table for state locking. Downstream Terraform roots use this remote backend; those with a partial `backend "s3" {}` block need `terraform init -backend-config=backend/<env>.hcl`.

## Step-by-Step

### 1. Build Contracts

```bash
cd contracts/savings && stellar contract build
cd ../registry && stellar contract build
```

### 2. Deploy to Testnet

Using the deployment script:

```bash
./deploy.sh
```

`deploy.sh` automatically:
1. Builds both Registry and Savings contracts
2. Sets up identity and funds deployer
3. Deploys contracts to Stellar Testnet
4. Updates `apps/web/.env.local` and `deployment-info.json`
5. Runs the post-deploy contract smoke tests automatically

---

## 🧪 Post-Deploy Smoke Testing

After deployment, verify that contract functions are responding properly on-chain:

```bash
# Run via npm script
npm run smoke-test

# Or run directly with parameters
./scripts/post-deploy-smoke-test.sh \
  --registry <REGISTRY_CONTRACT_ID> \
  --savings <SAVINGS_CONTRACT_ID> \
  --network testnet
```

The smoke test verifies core endpoints on both contracts:
- `Registry`: `get_group_count`, `get_all_groups`, `get_all_public_groups`
- `Savings`: `get_all_groups`

---

## 📦 Contract Event Log Archiving

To query Stellar Horizon/Soroban RPC for contract events since the last run and append them to a local JSONL archive:

```bash
# Run via npm script
npm run export-events

# Or run directly with options
./scripts/export-contract-events.sh \
  --output logs/contract-events.jsonl \
  --checkpoint logs/.event_checkpoint.json
```

Outputs:
- Archive file: `logs/contract-events.jsonl`
- Checkpoint file: `logs/.event_checkpoint.json`

---

## 4. Docker Build & Push

```bash
IMAGE_TAG="$(git rev-parse --short HEAD)"
docker build -t "ghcr.io/blockhaven-labs/esustellar-web:${IMAGE_TAG}" .
docker push "ghcr.io/blockhaven-labs/esustellar-web:${IMAGE_TAG}"
```

The Kubernetes manifests pull this web image from GHCR. The Terraform ECR
module defines separate AWS ECR repositories, but no current Terraform root
instantiates it, and no workflow builds or publishes images to those
repositories. The balance-exporter also has no configured image-publishing
destination.

## 4a. Rollout, then invalidate the CDN cache

**This step is mandatory after every deploy and is not optional.** See #1113.
There is no committed workflow that builds/publishes the image or applies the
Kubernetes manifests, so this invalidation is currently a manual operator step;
no GitHub Actions workflow runs it automatically. The
[post-deploy-smoke.yml](../.github/workflows/post-deploy-smoke.yml) workflow
only runs smoke tests after a deployment and does not deploy the image or
invalidate CloudFront.

```bash
# 1. Roll out the new image and wait for it to become ready first.
kubectl -n esustellar rollout status deployment/esustellar-web --timeout=10m

# 2. Only then invalidate the CloudFront cache.
CLOUDFRONT_DISTRIBUTION_ID="<distribution-id>" \
bash infra/scripts/invalidate-cdn-cache.sh \
  --paths '/*' \
  --wait
```

The script performs the rollout gate itself, so step 1 is belt-and-braces when
it is run locally by hand. Set `CLOUDFRONT_DISTRIBUTION_ID` to the distribution
ID for the environment and ensure the AWS credentials in the deploy environment
are authorized to create invalidations.

### Why the ordering matters

The CDN caches assets with `default_ttl 3600` and `max_ttl 86400`
(`infra/terraform/modules/cdn/main.tf`). A deploy ships new content-hashed
asset filenames, but it does not change the URLs of paths that are already
cached, so the previous build's assets remain served at the edge — for up to 24h
on any path that a cached HTML document or a third party links to directly. The
symptom is a mixed build in production: new HTML referencing hashed assets some
edge locations still serve from cache, or the reverse.

**Invalidating before the rollout finishes makes this worse**, not better: edge
locations refetch from pods that are still serving the old build and cache the
old assets again. Always wait for `rollout status` to report completion.

The CI/CD role already holds `cloudfront:CreateInvalidation`, scoped to this
project's distribution (`infra/terraform/modules/iam/main.tf`), so no IAM change
is required. For roots that instantiate the CDN module, its
`invalidation_required` and `invalidation_command` outputs expose the expected
step and command. The script also accepts the distribution ID via
`CLOUDFRONT_DISTRIBUTION_ID` or `--distribution-id`.

A single `/*` invalidation is one path, which is inside the 1000 free paths per
month. Do not loop over individual asset paths.

## 5. Kubernetes Deploy

```bash
ENVIRONMENT=mainnet
IMAGE_TAG="$(git rev-parse --short HEAD)"

# Pin the just-published immutable image in the environment overlay.
infra/scripts/deploy/set-image-tag.sh "$ENVIRONMENT" "$IMAGE_TAG"
infra/scripts/deploy/set-image-tag.sh --check "$ENVIRONMENT"

# Apply the overlay and wait until the new image is ready.
kubectl apply -k "infra/k8s/overlays/${ENVIRONMENT}"
kubectl -n esustellar rollout status deployment/esustellar-web --timeout=10m

# After the rollout succeeds, run the mandatory cache invalidation in §4a.
```

Use the same sequence for `staging` and `testnet`, with the corresponding
overlay and image tag. After every new image rollout, complete §4a before
considering the deploy finished.

A k8s rollout is rolled back with `infra/scripts/rollback/rollback.sh`, which
covers both the application layer and Terraform applies — see the scope block at
the top of that script for what it does **not** cover.

If the rollback is a deploy rather than a config revert, remember the CDN cache
invalidation step in §4a: a rolled-back build is subject to exactly the same
staleness as a rolled-forward one.

## CI Pipeline

There is currently no committed Docker image publishing or Kubernetes apply
workflow. Build, push, and deploy the GHCR image manually as described above.
The cache invalidation in §4a is part of that manual deploy sequence and must
run after the Kubernetes rollout completes.
