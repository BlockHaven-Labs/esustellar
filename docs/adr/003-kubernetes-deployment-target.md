# ADR 003: Kubernetes as the Production Deployment Target

**Status:** Accepted

**Date:** 2026-09-24 (first recorded); rationale expanded 2026-12-17

> Numbering note: this ADR shares the number 003 with
> [003-kubernetes-infrastructure-structure.md](./003-kubernetes-infrastructure-structure.md).
> Both filenames are linked from elsewhere in the repo, so neither is renumbered.
> **This** record decides *where production runs*; the other decides *how the
> Kubernetes manifests are laid out*. "ADR 003" without a qualifier in
> deployment or secrets docs means this one.

## Context

The repository told two incompatible deployment stories:

- **Vercel.** `scripts/generate-workflows.sh` can generate a
  `deploy-vercel.yml` workflow that runs `vercel --prod` for `apps/web`, and
  earlier revisions of `infra/docs/secrets.md` listed `VERCEL_TOKEN`,
  `VERCEL_ORG_ID` and `VERCEL_PROJECT_ID` as required CI secrets. A reader of
  that file alone would conclude the web app ships to Vercel.
- **Kubernetes.** `infra/secrets/README.md` inventories runtime secrets as
  Kubernetes `Secret`/`SealedSecret` objects; `infra/k8s/` holds a Kustomize
  `base/` with `overlays/{mainnet,staging,testnet}`; the monitoring stack in
  `infra/monitoring/` (Prometheus, Grafana, Loki, Promtail, Alertmanager) is
  written as Kubernetes workloads that scrape the cluster; and CI already
  validates those manifests (`k8s-overlay-validation.yml`, the kustomize job
  in `infra-ci.yml`, `validate-sealed-secrets.yml`).

Two further facts complicate the picture and are recorded here so the decision
is not read as stronger than the evidence:

- **No Terraform root provisions a Kubernetes cluster.** The shared modules in
  `infra/terraform/modules/` are `vpc`, `iam`, `cdn`, `dns`, `ecr`, `ssl` and
  `storage`; there is no EKS resource. The cluster is provisioned and its
  kubeconfig is managed outside this repository.
- **ECS also appears.** `infra/testnet/main.tf` defines an ECS Fargate
  cluster, task definition and service for the testnet web app, and the `iam`
  module defines `ecs_execution`/`ecs_task` roles. `infra/monitoring/ecs/`
  documents ECS-level observability as a legacy path.
- **Nothing deploys automatically.** No committed workflow runs
  `kubectl apply`, `vercel`, or an ECS deploy; Kubernetes manifests are applied
  manually.

Which target is authoritative decides where secrets live, which monitoring is
authoritative, which manifests reviewers must treat as production, and which
cost estimates matter. It is expensive to reverse once data, DNS and alerting
are wired to one platform, so it needs an explicit record rather than being
inferred from whichever file a contributor reads first.

## Decision

1. **Kubernetes is the production deployment target** for mainnet and staging,
   and the intended target for testnet. The canonical workload definitions are
   the Kustomize overlays in `infra/k8s/` (layout governed by
   [ADR 003 — infrastructure structure](./003-kubernetes-infrastructure-structure.md)
   and [ADR 004](./004-infrastructure-source-of-truth-topology.md)).
2. **Vercel is not a production path.** The generated Vercel workflow is
   optional, non-canonical and not committed. It may be used for preview
   deployments of `apps/web` only if its `--prod` flag is removed; Vercel
   credentials are never required to deploy production.
3. **ECS is legacy.** The ECS resources in `infra/testnet/` and the ECS IAM
   roles are not extended. Moving the testnet web app onto the `testnet`
   Kubernetes overlay, then removing the ECS resources, is a separate change.
4. **Docker Compose** remains the local-development and sandbox environment;
   it is not a deployment target.
5. **Smart contracts** deploy to Stellar/Soroban via `deploy.sh`. That is
   independent of where the off-chain services run and is not affected by this
   ADR.

## Rationale

- **The investment is already in Kubernetes.** Three maintained overlays with
  per-environment configuration, network policies, a cluster-native monitoring
  and alerting stack, and CI that validates those manifests on every PR. The
  Vercel path is a single generated template with no committed workflow.
- **The workload is not frontend-only.** Next.js hosting is one piece; the
  balance exporter, Prometheus/Alertmanager, Loki/Promtail and key operations
  (`infra/k8s/keyops.yaml`) are long-running services that a serverless
  frontend host does not run. Splitting the web app onto Vercel would leave
  two platforms to secure, monitor and pay for.
- **One secret model.** Runtime secrets live in Kubernetes (Sealed Secrets as
  the target state); CI secrets stay limited to what committed workflows read.
  A Vercel production path would add a third, separately rotated secret store.
- **Observability coverage.** The dashboards and alerts assume cluster
  scraping. Neither Vercel nor the legacy ECS path is covered by them.
- **Portability.** Kubernetes manifests are not tied to one vendor; the cluster
  can be run on EKS or elsewhere without rewriting workloads.

### Alternatives considered

| Option | Why not chosen |
|---|---|
| Vercel for `apps/web`, Kubernetes for everything else | Two production platforms, two secret stores, web app outside the monitoring stack; still needs Kubernetes for the services |
| ECS Fargate (extend `infra/testnet/`) | Only one environment exists; the monitoring, secrets and overlay work is Kubernetes-native and would have to be rebuilt |
| Docker Compose on VMs | No rolling deploys, scheduling or network policy; acceptable for local and sandbox only |

## Infrastructure cost impact

- Resources added/changed: none by this ADR. It records a decision; it
  provisions nothing.
- Expected delta: a Kubernetes cluster has a fixed control-plane and node
  baseline that Vercel's per-usage pricing avoids at low traffic. The cluster
  is provisioned outside this repo, so `infracost.yml` does not estimate it.
  Retiring the testnet ECS service (Decision 3) removes a Fargate task.
- Cost/availability tradeoff accepted: a higher fixed baseline in exchange for
  one platform that also runs the monitoring and support services.

## Consequences

### Positive

- One answer to "where does production run", used by `infra/README.md`,
  `infra/docs/secrets.md` and `infra/secrets/README.md`.
- Reviewers know which manifests are production-relevant (`infra/k8s/`), and
  which secrets are required versus optional.
- Monitoring and alerting cover the whole production footprint.

### Negative

- The cluster itself is not codified in this repo; provisioning and kubeconfig
  management remain manual, out-of-band operations.
- There is no committed apply workflow, so deploys are manual and depend on
  operator discipline (see
  [the dual manifest-tree incident runbook](../runbooks/dual-manifest-tree-incident.md)).
- Legacy ECS resources and the Vercel template remain in the repo until they
  are removed separately, so contributors can still find them.

### Neutral

- Contract deployment to Stellar/Soroban is unchanged.
- The Vercel template stays available for previews if it is changed to drop
  `--prod`.

## Follow-ups

- Codify the cluster (for example an EKS module) or document where it is
  provisioned and who owns it.
- Add a reviewed apply workflow for `infra/k8s/` overlays.
- Migrate the testnet web app from ECS to the `testnet` overlay and remove the
  ECS resources and roles.
- Remove `--prod` from the Vercel template in `scripts/generate-workflows.sh`,
  or delete the template.

## References

- [infra/README.md](../../infra/README.md): canonical sources and apply order
- [infra/secrets/README.md](../../infra/secrets/README.md): authoritative secrets inventory
- [infra/docs/secrets.md](../../infra/docs/secrets.md): CI secrets checklist
- [infra/monitoring/ecs/README.md](../../infra/monitoring/ecs/README.md): the legacy ECS path
