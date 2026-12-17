variable "aws_region" {
  description = "AWS region for infrastructure resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment (testnet, staging, mainnet). No default — must be explicitly set via -var-file or -var to avoid accidentally targeting production."
  type        = string

  validation {
    condition     = contains(["testnet", "staging", "mainnet"], var.environment)
    error_message = "Environment must be one of: testnet, staging, mainnet."
  }
}

variable "project_name" {
  description = "Project name prefix used for resource naming"
  type        = string
  default     = "esustellar"
}

variable "enable_logging" {
  description = "Enable audit logging (VPC flow logs, access logs)"
  type        = bool
  default     = true
}

variable "allowed_ingress_cidrs" {
  description = "List of CIDR blocks allowed to access public resources"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

# #1545: default to one NAT gateway per AZ (the VPC module's resilient default).
# Set to 1 only for a deliberate cost tradeoff, e.g. testnet; infracost.yml
# surfaces the EIP + NAT gateway hour difference on PRs.
variable "nat_gateway_count" {
  description = "Number of NAT gateways (null = one per availability zone for AZ redundancy; 1 = cost-saving shared single NAT gateway)"
  type        = number
  default     = null

  validation {
    condition     = var.nat_gateway_count == null || (var.nat_gateway_count >= 1 && var.nat_gateway_count == floor(var.nat_gateway_count))
    error_message = "nat_gateway_count must be null or a whole number of at least 1."
  }
}
