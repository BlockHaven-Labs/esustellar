# GitHub Actions and Deployment

GitHub Actions currently runs validation and test workflows, but there is no
committed workflow that builds or publishes the web image or applies the
Kubernetes manifests. The
[post-deploy-smoke.yml](../.github/workflows/post-deploy-smoke.yml) workflow
only runs smoke tests after a successful deployment; it does not deploy or
invalidate the CDN.

The current Kubernetes deployment is manual. For every new image, follow the
build, overlay apply, and rollout steps in [the deployment guide](deployment.md).
Run the repo-relative commands from the repository root.
After `kubectl rollout status` succeeds, invalidate CloudFront as the final
deployment step:

```bash
CLOUDFRONT_DISTRIBUTION_ID="<distribution-id>" \
bash infra/scripts/invalidate-cdn-cache.sh --paths '/*' --wait
```

The invalidation script waits for the `esustellar-web` rollout itself and exits
without invalidating if the rollout has not completed. Set the distribution ID
for the target environment and use AWS credentials authorized to create the
invalidation. Do not consider the deploy complete until this step succeeds.

See [the deployment guide](deployment.md) for why invalidation must follow the
rollout and for the rollback procedure.
