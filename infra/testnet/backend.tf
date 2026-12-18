# State bucket, key, region and lock table are supplied by backend/testnet.hcl.
# Initialise with:
#   terraform init -reconfigure -backend-config=backend/testnet.hcl
# Without that partial backend config this root is not configured for remote
# state, so never apply from an init that omitted it.
terraform {
  backend "s3" {}
}
