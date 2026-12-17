# Audit verification: ADR tree topology/cost template, Grafana datasources and Prometheus storage

For each issue below, this records where the requested behaviour exists and the
small documentation corrections made alongside it. Nothing was deployed.

## #1539: ADR for parallel manifest trees and Terraform roots

- **Resolution:** ADR 004 records the canonical Kubernetes tree, the legacy
  `k8s/` reference tree, the non-existent `environments/testnet/k8s/` tree and
  the four Terraform state roots. The overlapping Kubernetes-structure ADR was
  assigned its own number (005) so the ADR index no longer has two 003s, and
  cross-references were updated.
- **Evidence:** `docs/adr/004-infrastructure-source-of-truth-topology.md`,
  `docs/adr/005-kubernetes-infrastructure-structure.md`, `docs/adr/README.md`.
- **Status:** Satisfied.

## #1540: ADR template infrastructure cost impact

- **Resolution:** The template already includes an "Infrastructure cost impact"
  section tied to `infracost.yml`. ADR 004 and ADR 005 now also include that
  section, so accepted decisions follow the template rather than only new ones.
- **Evidence:** `docs/adr/000-template.md`,
  `docs/adr/004-infrastructure-source-of-truth-topology.md`,
  `docs/adr/005-kubernetes-infrastructure-structure.md`.
- **Status:** Satisfied.

## #1541: Grafana datasource provisioning not duplicated

- **Resolution:** `datasources/datasources.yaml` is intentionally not listed
  under `resources`; it is generated once as the `grafana-datasources` ConfigMap
  and mounted once at `/etc/grafana/provisioning/datasources`. There is no
  second datasource provisioning file.
- **Evidence:** `infra/monitoring/grafana/kustomization.yaml`
  (`configMapGenerator`, exclusion comment), `infra/monitoring/grafana/datasources/`,
  `infra/monitoring/grafana/grafana-deployment.yaml` (volume mount).
- **Status:** Satisfied.

## #1542: Prometheus persistent storage

- **Resolution:** The TSDB path `/prometheus` is backed by the
  `prometheus-data` PersistentVolumeClaim (50Gi, ReadWriteOnce), sized for the
  30-day retention (`--storage.tsdb.retention.time=30d`). It is not `emptyDir`.
- **Evidence:** `infra/monitoring/prometheus/prometheus-deployment.yaml`
  (`--storage.tsdb.path`, `persistentVolumeClaim` to `prometheus-data`).
- **Status:** Satisfied.
