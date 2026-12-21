environment = "staging"
# #1647: explicit, not a variable default. 0.0.0.0/0 keeps the ALB publicly
# reachable on 80/443; narrow this list to restrict it.
allowed_ingress_cidrs = ["0.0.0.0/0"]
