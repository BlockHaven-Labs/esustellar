# nginx/

## Status and scope

This configuration is **active and intentional**, not stale:

- The root `docker-compose.yml` builds this `Dockerfile` as the `nginx` service
  and bind-mounts `nginx/certs/` to `/etc/nginx/certs` for local HTTPS.
- `nginx.conf` proxies `/api/` to the compose `web:3000` service and includes
  `rate-limit.conf`, so edits here affect local/non-Kubernetes deployments only.

## Relationship to Kubernetes

This config is **not** used on the cluster. `infra/k8s/base/ingress.yaml`
sets `ingressClassName: nginx`, which targets the cluster-installed
ingress-nginx controller. Cluster routing, TLS and rate limiting are configured
through that controller's Ingress resources/annotations, not these files. Do not
copy `nginx/certs/` into a cluster Secret; use the environment's sealed-secret
and cert-manager flow described in `infra/README.md`.
