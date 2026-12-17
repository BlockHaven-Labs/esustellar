# EsuStellar Staging Environment (Terraform)

Terraform workspace that provisions the staging environment. Staging mirrors
production at reduced scale (fewer replicas) for integration testing.

## Contents

```
environments/staging/
├── main.tf            # Namespace + config map for staging
├── variables.tf       # Input variables (scale, network, kube context)
├── outputs.tf         # Namespace / config map / replica outputs
├── terraform.tfvars   # Default staging values (reduced scale)
└── README.md          # This file
```

## Usage

```bash
cd environments/staging
terraform init -backend-config=backend/staging.hcl
terraform plan
terraform apply
```

## Notes

- Uses the `kubernetes` provider and targets the `staging` kubeconfig context.
- `web_replicas` defaults to `2` to keep staging cheaper than production while
  still exercising multi-replica behaviour.
- Secrets are not managed here — supply them via the existing secrets tooling
  under `infra/secrets/`.

## Kubernetes manifests

This Terraform workspace has no `k8s/` directory. The application workloads for
staging (Deployment, Service, Ingress, HPA) are defined in
`infra/k8s/overlays/staging` (Kustomize, on top of `infra/k8s/base`) and applied
with `kubectl apply -k infra/k8s/overlays/staging`. The namespace and config map
created here must exist before applying that overlay.

## Prerequisites

Aligned with the testnet README (the two workspaces differ in purpose, not in
required tooling basics):

- Terraform 1.6.x (the root pins `~> 1.6.0`)
- kubectl, with a `staging` kubeconfig context
- Access to the Terraform backend (`backend/staging.hcl`)
- Secrets supplied via `infra/secrets/` (never committed)
- Node.js 20+ and Docker are optional, only needed if validating the web image
  or local compose stack; they are not required to apply this workspace.

## Setup steps

1. Configure the `staging` kube context and confirm `kubectl config current-context`.
2. Ensure the staging state backend exists and credentials are configured.
3. Run `terraform init -backend-config=backend/staging.hcl`, then review `terraform plan` and apply.
4. Apply the canonical workload overlay described under "Kubernetes manifests" below.
5. Supply runtime secrets separately through `infra/secrets/`.

See also the archived [testnet workspace README](../testnet/README.md) for the
contract-deployment and Docker Compose workflow, which is not duplicated here.
