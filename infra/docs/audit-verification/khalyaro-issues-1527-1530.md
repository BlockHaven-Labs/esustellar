# Audit verification: environment README parity, nginx scope, example-env relationship and regional DR

For each issue below, this records the documented behaviour and the corrections
made to remove stale or contradictory instructions. Nothing was deployed.

## #1527: staging and testnet README consistency

- **Resolution:** Both READMEs now list the same baseline prerequisites (Git,
  Terraform >= 1.6 and backend access when provisioning AWS, kubectl/context,
  secrets via `infra/secrets/`, Node.js 20+) and cross-link each other for their
  different scopes. Staging's stale Terraform 1.5+ requirement is corrected.
  Testnet's stale instruction to treat `k8s/config/*` as authoritative is
  replaced with the canonical `infra/k8s/overlays/testnet/` flow.
- **Evidence:** `environments/staging/README.md`,
  `environments/testnet/README.md`.
- **Status:** Satisfied.

## #1528: relationship of top-level nginx/ to ingress-nginx

- **Resolution:** The README now states this tree is active (not stale) and is
  built by the root `docker-compose.yml` for local/non-Kubernetes HTTPS,
  proxying to `web:3000` and including `rate-limit.conf`. It explicitly states
  that cluster traffic uses `ingressClassName: nginx` from
  `infra/k8s/base/ingress.yaml` via the cluster ingress-nginx controller and
  that `nginx/certs/` must not be copied into cluster Secrets.
- **Evidence:** `nginx/README.md`, `docker-compose.yml` (`nginx` service),
  `infra/k8s/base/ingress.yaml`.
- **Status:** Satisfied.

## #1529: relationship of the three example environment/secrets files

- **Resolution:** `docs/env-vars.md` has the three-file table and each template
  header explains its purpose. `infra/secrets/README.md`, the authoritative
  inventory, previously said there were only two files; it now lists the testnet
  Docker Compose secrets file, explains that it is file-based and outside the
  root/infra dotenv sync check, and links all three.
- **Evidence:** `infra/secrets/README.md` ("The three example secrets files"),
  `docs/env-vars.md`, `.env.example`,
  `infra/secrets/templates/.env.example`,
  `environments/testnet/config/secrets.example`.
- **Status:** Satisfied.

## #1530: regional AWS outage DR plan

- **Resolution:** `docs/runbooks/regional-outage-dr.md` records RTO (4 hours to
  restore the web interface) and RPO targets (0 for on-chain funds, 15 minutes
  for the indexer), triage, secondary-region bootstrap, restore and failback.
  This change corrects two inaccurate assumptions: the Terraform root creates
  only storage/VPC (not ECR/ALB/cluster), and backups are timestamped rather
  than a `latest.sql.gz` key. It adds explicit pre-outage assumptions and
  known gaps (no state CRR, backup bucket locality, secondary cluster and
  monitoring prerequisites), so the targets are not presented as guaranteed.
- **Evidence:** `docs/runbooks/regional-outage-dr.md` (sections 2, 3, 4 and 5),
  `docs/disaster-recovery.md` (targets table and link).
- **Status:** Satisfied as a documented plan. The drill/target verification
  still requires an operator exercise; this audit does not claim one occurred.
