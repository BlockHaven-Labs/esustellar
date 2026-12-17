# Committed on purpose: non-sensitive settings only (namespace, context, replica
# count, network, public RPC URL). Never add keys, tokens or passwords here; pass
# those as TF_VAR_* environment variables.
namespace       = "esustellar-staging"
kube_context    = "staging"
web_replicas    = 2
stellar_network = "testnet"
soroban_rpc_url = "https://soroban-testnet.stellar.org"
