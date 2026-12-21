# k8s/ (DEPRECATED, legacy flat manifests)

> **Do not add or edit resources here.** The canonical Kubernetes tree is
> `infra/k8s/` (Kustomize `base/` + `overlays/{mainnet,staging,testnet}`), as
> recorded in `infra/README.md`, `docs/adr/005-kubernetes-infrastructure-structure.md` and
> `docs/adr/004-infrastructure-source-of-truth-topology.md`.
> Per ADR 005, nothing here is deleted until the gaps below are closed.

If manifests from both trees were already applied to a cluster, follow the
[dual manifest tree incident runbook](../docs/runbooks/dual-manifest-tree-incident.md).

This tree is plain per-environment YAML with no `kustomization.yaml`. Nothing in
`.github/workflows/` applies it (or `infra/k8s/`); manifests are applied manually.

## Why it still exists

`infra/k8s/` is not yet self-sufficient. Do not delete this directory until each
of these is migrated or confirmed unused in the live clusters:

| Still only here | Details |
|---|---|
| `config/*-configmap.yaml` | Define `esustellar-config`, including the non-sensitive `NODE_ENV` setting. The legacy Deployments can additionally consume an externally provisioned `esustellar-secrets` Secret when present; no raw Secret manifests or values are committed. The `infra/k8s` base Deployment instead reads ConfigMap `esustellar-web-config` and Secret `esustellar-web-secrets`, which are **not defined anywhere in this repo**. Confirm which names exist in each cluster before consolidating. |
| `namespaces/*.yaml` | `infra/k8s` overlays set a `namespace:` but contain no `Namespace` resource. |
| `monitoring/` | Only Kubernetes-deployable Loki and Promtail manifests. The balance-exporter manifest was moved to `infra/monitoring/prometheus/` in #1122. See `monitoring/README.md`. |

`scripts/sync-contract-ids.sh` and `infra/scripts/validate-configmaps.py` still
read or write `config/`. `.github/workflows/secret-scanning.yml` runs Gitleaks
on every pull request across the changed commit range (including `infra/`,
`environments/` and `k8s/config/`) and checks the manifest trees for raw Secret
values.

## Duplicated and superseded

`deployments/*.yaml` and `web/` duplicate the web Deployment, HPA and Service now
owned by `infra/k8s/`. If they disagree with `infra/k8s/`, `infra/k8s/` wins.
