environment = "testnet"
# Cost tradeoff (#1545): testnet accepts a single shared NAT gateway; mainnet
# and staging keep the module default of one NAT gateway per AZ.
nat_gateway_count = 1
# #1647: explicit, not a variable default. 0.0.0.0/0 keeps the ALB publicly
# reachable on 80/443; narrow this list to restrict it.
allowed_ingress_cidrs = ["0.0.0.0/0"]
