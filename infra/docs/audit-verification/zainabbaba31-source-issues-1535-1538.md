# Audit verification: legacy Kubernetes manifests and rollout labels

For each issue below, this records the repository state found on the current
`main` baseline and whether a code change beyond this verification was needed.
Nothing was deployed.

## #1535: web image repository mismatch

- **Resolution:** Both manifest trees now name the same repository,
  `ghcr.io/blockhaven-labs/esustellar-web`. The legacy tree uses `:latest` in
  `k8s/web/deployment.yaml` and environment tags in `k8s/deployments/*.yaml`;
  the canonical tree uses a placeholder `:latest` in the base and overrides it
  per overlay (`mainnet-latest`, `staging-latest`, `testnet-latest`).
- **CI fact checked:** `.github/workflows/web-ci.yml` runs lint, typecheck,
  unit tests and a production build only. It has no Docker login, image build,
  push, or registry configuration, so it does not publish to either repository.
  `infra/scripts/validate-image-references.sh` and the `image-references` job in
  `k8s-overlay-validation.yml` enforce the single canonical GHCR path.
- **Evidence:** `k8s/web/deployment.yaml`, `k8s/deployments/*.yaml`,
  `infra/k8s/base/deployment.yaml`, `infra/k8s/overlays/*/kustomization.yaml`,
  `.github/workflows/web-ci.yml`.
- **Status:** Satisfied.

## #1536: testnet contract-ID placeholders

- **Resolution:** `k8s/config/testnet-configmap.yaml` is populated with the
  three real testnet IDs (`CAGY...FUN`, `CDFH...UC2`, `CAGY...FUN`), annotated
  `esustellar.io/config-source: deployment-info.json`, and matches
  `deployment-info.json` (`network: testnet`, deployed 2026-05-05). It is not
  empty. No workflow in `.github/workflows/` runs `kubectl apply` against this
  tree; manifests are applied manually and `k8s/README.md` records that fact.
- **Evidence:** `k8s/config/testnet-configmap.yaml`, `deployment-info.json`,
  `k8s/README.md`.
- **Status:** Satisfied. The IDs still require re-checking after any contract
  redeploy, as the manifest comment notes.

## #1537: mainnet and staging ConfigMaps

- **Resolution:** Neither file contains empty-string contract IDs. Both use
  `${...}` substitution tokens, carry comments stating they are templates only,
  and are annotated `esustellar.io/config-template: "true"`. Documentation
  requires rendering through `infra/scripts/render-configmap.sh` and validating
  with `infra/scripts/validate-configmaps.{py,sh}`, which reject empty values
  and unresolved `${...}` placeholders before manual application.
- **Evidence:** `k8s/config/mainnet-configmap.yaml`,
  `k8s/config/staging-configmap.yaml`, `k8s/config/README.md`,
  `infra/scripts/render-configmap.sh`. No CI workflow applies either file
  directly.
- **Status:** Satisfied.

## #1538: version label in base kustomization

- **Resolution:** `infra/k8s/base/kustomization.yaml` includes
  `app.kubernetes.io/version: "latest"` in `commonLabels`. Each overlay replaces
  it via its own `commonLabels` with the matching image tag:
  `mainnet-latest`, `staging-latest`, or `testnet-latest`. The base value is
  only a safe placeholder because each deployable overlay overrides it.
- **Evidence:** `infra/k8s/base/kustomization.yaml`,
  `infra/k8s/overlays/{mainnet,staging,testnet}/kustomization.yaml`.
- **Status:** Satisfied.
