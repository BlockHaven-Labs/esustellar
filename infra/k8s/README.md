# Kubernetes manifests

Two manifest trees exist:

| Tree | Role |
| ---- | ---- |
| `infra/k8s/base` + `infra/k8s/overlays/{mainnet,staging,testnet}` | Kustomize-based, authoritative for the web app. CI renders each overlay and checks Service selectors against Deployment labels (`k8s-overlay-validation.yml`). |
| `k8s/{namespaces,deployments,config,web,monitoring}` | Flat per-environment manifests (namespaces, config maps, externally provisioned runtime Secrets, monitoring). |

## Web image repository (#1288)

Both trees must pull the web app from
`ghcr.io/blockhaven-labs/esustellar-web`. Tags are environment-specific
(`latest` in the base/flat manifests, `<env>-latest` in the overlays), but the
repository is not: ECR is declared in Terraform and not published to by any
workflow (see `infra/terraform/README.md`). `web-ci.yml` has no image-build or
push step, so GHCR is the only registry with a documented publication path.

`infra/scripts/validate-image-references.sh` enforces this across both trees
and is run by `.github/workflows/k8s-overlay-validation.yml`. See
`docs/runbooks/dual-manifest-tree-incident.md` if drift was already applied.

## Namespaces (#1232)

| Environment | `k8s/namespaces/*.yaml` | Kustomize overlay |
| ----------- | ----------------------- | ----------------- |
| testnet | `esustellar-testnet` | `esustellar-testnet` |
| staging | `esustellar-staging` | `esustellar-staging` |
| mainnet | `esustellar` | `esustellar` |
| monitoring | n/a | `esustellar-monitoring` |

The legacy Namespace, Deployment and ConfigMap target the canonical mainnet
namespace, `esustellar`; runtime Secrets are provisioned out-of-band. The overlay
validation workflow checks namespace parity between both trees and the monitoring
Kustomizations.

## Flat deployments vs base (#1231)

`k8s/deployments/*.yaml` define the same resource requests/limits and complete
readiness and liveness probes as `infra/k8s/base/deployment.yaml`. The overlay
validator checks their parity; keep both trees aligned when editing either one.

## `environments/testnet/k8s` (#1233)

`environments/testnet/` contains no `k8s/` directory, so there is no duplicate
of `infra/k8s/overlays/testnet`; the overlay is the only source of truth.

## Network policy to monitoring mapping (#1297, #1665, #1666)

`esustellar` runs a default-deny ingress policy. Scraping still works because
`infra/k8s/network-policies.yaml` contains an explicit exception:

| Policy | Namespace / selector | Port | Consumer |
|---|---|---|---|
| `deny-all-ingress` | all pods in `esustellar` | — | baseline deny |
| `allow-monitoring` | pods labelled `app: esustellar-web` from namespace `esustellar-monitoring` | 9464 | Prometheus `esustellar-web` scrape job |

Prometheus's `kubernetes_sd_configs` is scoped to `namespaces: [esustellar]` and
its relabel rule rewrites every target to port `9464`, so the policy port and the
scrape port agree. `infra/monitoring/prometheus/prometheus-deployment.yaml`
declares the `esustellar-monitoring` namespace, which is the canonical deployed
stack; root `monitoring/` and `k8s/monitoring/` are legacy/reference trees.
Prometheus initiates the scrape, and NetworkPolicy permits response traffic for
that connection, so web pods do not need a separate egress exception to the
monitoring namespace.

The egress policies also default-deny, then allow DNS (TCP/UDP 53) and web
traffic on TCP 80/443. These standard Kubernetes NetworkPolicies limit ports,
not DNS names, so the web rule is not an endpoint allowlist: it permits
connections to any destination on those ports. Tightening it to named Stellar
RPC/API endpoints requires an FQDN-aware CNI policy or a maintained destination
CIDR allowlist; neither is configured here. The application currently has no
database dependency.

Verification after any policy change (do not assume the manifest is enough):

```bash
kubectl -n esustellar get netpol allow-monitoring -o yaml
kubectl -n esustellar-monitoring run netpol-probe --rm -it --image=curlimages/curl -- \
  curl -sS --max-time 5 http://esustellar-web.esustellar.svc.cluster.local:9464/metrics
kubectl -n esustellar-monitoring port-forward svc/prometheus 9090:9090
# check the `esustellar-web` target is UP at http://localhost:9090/targets
```

If the probe times out, check the namespace label
`kubernetes.io/metadata.name=esustellar-monitoring` and the pod label
`app=esustellar-web` before changing the policy.

## Image tags (#1469)

`infra/k8s/base/deployment.yaml` uses `:latest` only as a placeholder, and the overlays
default to the moving `mainnet-latest`, `staging-latest` and `testnet-latest` tags. A
moving tag means a deploy runs whatever was pushed last, so a rollback or an audit cannot
say which build was live. Never apply the default overlay unchanged. The manual deploy
sequence pins the image before applying, using a release version, a git commit SHA or a
digest:

```bash
infra/scripts/deploy/set-image-tag.sh mainnet 1.4.2          # or a git SHA, or sha256:<digest>
infra/scripts/deploy/set-image-tag.sh --check mainnet        # exits 1 unless the rendered image is pinned
```

The script rejects `latest` and `*-latest`, edits the overlay only in the working tree
(do not commit the result), and `--check` renders the overlay so it can gate a deploy.
Run `--check` after setting the tag and before `kubectl apply`.
Record the tag or digest you deployed; `infra/scripts/rollback/rollback.sh` and the rollout
history are only as precise as that value.
## Ingress hosts and TLS (#1471, #1472)

The base Ingress and Certificate use the mainnet apex domain. Every overlay patches
them so each environment claims only its own hostname, matching the per-environment
record created by `infra/terraform/modules/dns` (`${environment}.${domain_name}`):

| Overlay | Ingress host and TLS host | TLS secret |
| ------- | ------------------------- | ---------- |
| mainnet | `esustellar.io` | `esustellar-web-tls` |
| staging | `staging.esustellar.io` | `esustellar-web-tls-staging` |
| testnet | `testnet.esustellar.io` | `esustellar-web-tls-testnet` |

TLS is **explicit-Certificate driven** (#1663): `infra/k8s/base/certificate.yaml` is the only
source of the TLS secret. The Ingress deliberately has no `cert-manager.io/cluster-issuer`
annotation, because with one cert-manager would also create its own Certificate for the
same secret and the two would fight over it. The Ingress `tls.secretName` must equal the
Certificate's `secretName` in every overlay.

`k8s-overlay-validation.yml` renders each overlay and fails if the Ingress host, the
TLS hosts or secret, or the Certificate `dnsNames` drift from the table above, or if an
issuer annotation appears on the Ingress.

## Autoscaling (#1473, #1664)

`infra/k8s/base/hpa.yaml` scales on CPU (70%) and memory (80%). The memory target is
measured against the Deployment's 128Mi memory request (not its 512Mi limit).
Request-rate or latency scaling needs a custom or external metrics adapter, which
this cluster does not provide, so it is not configured.
The overlay validation fails if the rendered HPA stops scaling on either `cpu` or `memory`.

## Staging network (#1470)

Staging targets the Stellar **testnet** on purpose: there is no separate staging network.
It differs from the testnet overlay by namespace, replica count, probe timing, hostname and
TLS secret, not by `NEXT_PUBLIC_NETWORK` / `STELLAR_NETWORK`. The overlay validation pins
the expected network for each overlay, so changing it is a deliberate edit to the workflow
matrix as well as the overlay.
