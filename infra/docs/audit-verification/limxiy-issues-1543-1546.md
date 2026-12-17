# Audit verification: Alertmanager HA, monitoring NetworkPolicy, NAT tradeoff and VPC flow logs

For each issue below, this records the implemented behaviour and what remains a
deliberate, documented tradeoff. Nothing was applied to AWS or a cluster.

## #1543: Alertmanager replicas

- **Resolution:** Alertmanager runs 3 replicas with preferred pod anti-affinity,
  gossip peer discovery through the headless `alertmanager-cluster` Service
  (`--cluster.peer`), and a PodDisruptionBudget with `minAvailable: 2`. That is
  Alertmanager's recommended three-node quorum and prevents a node drain from
  taking the alerting pipeline offline.
- **Evidence:** `infra/monitoring/prometheus/alertmanager-deployment.yaml`
  (`spec.replicas: 3`, affinity, gossip args, `PodDisruptionBudget`).
- **Status:** Satisfied.

## #1544: monitoring NetworkPolicy mapping

- **Resolution:** `allow-monitoring` in namespace `esustellar` selects
  `app: esustellar-web` and admits TCP ingress on port `9464` only from the
  `esustellar-monitoring` namespace. That matches the Prometheus
  `esustellar-web` scrape job, which discovers pods in `esustellar` and
  rewrites every target to `:9464`.
- **Evidence:** `infra/k8s/network-policies.yaml` (`allow-monitoring`),
  `infra/monitoring/prometheus/prometheus-deployment.yaml` (`esustellar-web`
  scrape job, relabel replacement `$1:9464`), `infra/k8s/README.md` (mapping
  table).
- **Regression guard:** `.github/workflows/infra-ci.yml` now checks these four
  values together so a future relabel or policy edit cannot silently drift.
- **Status:** Satisfied by inspection and guarded in CI; the live cluster was
  not modified.

## #1545: NAT gateway redundancy vs cost

- **Resolution:** The shared Terraform root now uses `nat_gateway_count = null`
  by default, which the VPC module expands to one NAT gateway per availability
  zone. `environments/testnet.tfvars` and `infra/testnet/main.tf` explicitly
  set `1` as a documented cost-saving tradeoff for testnet; mainnet and staging
  retain per-AZ redundancy. `modules/vpc/variables.tf` documents the cost and
  outage tradeoff and `infracost.yml` will surface the difference on PRs.
- **Evidence:** `infra/terraform/main.tf`, `infra/terraform/variables.tf`,
  `environments/testnet.tfvars`, `infra/testnet/main.tf`,
  `infra/terraform/modules/vpc/variables.tf` (`nat_gateway_count`),
  `infra/terraform/README.md`.
- **Status:** Satisfied as a documented, explicit tradeoff.

## #1546: VPC flow logs enabled

- **Resolution:** The VPC module creates `aws_flow_log` with
  `traffic_type = "ALL"` pointing at a dedicated 30-day CloudWatch log group and
  a scoped IAM role. `enable_flow_logs` defaults to `true`; the root passes
  `enable_logging`, which also defaults to `true`. This is implemented, not just
  promised in the header comment.
- **Evidence:** `infra/terraform/modules/vpc/main.tf` (`aws_flow_log`,
  `aws_cloudwatch_log_group.flow_log`, flow-log IAM role/policy),
  `infra/terraform/modules/vpc/variables.tf` (`enable_flow_logs`),
  `infra/terraform/main.tf` (`enable_flow_logs = var.enable_logging`).
- **Status:** Satisfied.
