# #551: VPC module — production-grade networking with public/private subnets,
# NAT gateways, and VPC flow logs.

locals {
  name_prefix       = "${var.project_name}-${var.environment}"
  nat_gateway_count = var.enable_nat_gateway ? (var.nat_gateway_count == null ? length(var.availability_zones) : var.nat_gateway_count) : 0
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "${local.name_prefix}-vpc"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

# --- Internet Gateway ---

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

# --- Public Subnets ---

resource "aws_subnet" "public" {
  count                   = length(var.public_subnet_cidrs)
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "${local.name_prefix}-public-${var.availability_zones[count.index]}"
    Tier = "public"
  }
}

# --- Private Subnets ---

resource "aws_subnet" "private" {
  count             = length(var.private_subnet_cidrs)
  vpc_id            = aws_vpc.this.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "${local.name_prefix}-private-${var.availability_zones[count.index]}"
    Tier = "private"
  }
}

# --- NAT Gateway (one per AZ for HA) ---

resource "aws_eip" "nat" {
  count  = local.nat_gateway_count
  domain = "vpc"

  tags = {
    Name = "${local.name_prefix}-nat-eip-${count.index}"
  }
}

resource "aws_nat_gateway" "this" {
  count         = local.nat_gateway_count
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  lifecycle {
    precondition {
      condition     = local.nat_gateway_count <= length(var.availability_zones)
      error_message = "nat_gateway_count cannot exceed the number of availability zones."
    }
  }

  tags = {
    Name = "${local.name_prefix}-nat-${count.index}"
  }

  depends_on = [aws_internet_gateway.this]
}

# --- Route Tables ---

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = {
    Name = "${local.name_prefix}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  count          = length(var.public_subnet_cidrs)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  count  = local.nat_gateway_count > 0 ? local.nat_gateway_count : 1
  vpc_id = aws_vpc.this.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = local.nat_gateway_count > 0 ? aws_nat_gateway.this[count.index].id : null
  }

  tags = {
    Name = "${local.name_prefix}-private-rt-${count.index}"
  }
}

resource "aws_route_table_association" "private" {
  count          = length(var.private_subnet_cidrs)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index % length(aws_route_table.private)].id
}

# --- Security Groups ---
#
# #1112: the module previously created no security groups at all, which meant a
# future database module would have had to reopen this module to add them. The
# two groups below are the ones the current topology actually needs, and their
# IDs are exported in outputs.tf so `aws_db_instance` / `aws_rds_cluster` can
# consume them directly.
#
# ALB -> workload is the only inbound path. The workload group egresses to the
# internet via NAT for outbound Stellar RPC/Horizon calls, so egress stays open;
# inbound is what a security group meaningfully restricts.

resource "aws_security_group" "alb" {
  name        = "${local.name_prefix}-alb"
  description = "Public-facing load balancer; terminates TLS for ${var.domain_suffix}"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${local.name_prefix}-alb"
  }
}

# The ALB's rules are separate resources: its egress names the workload group and
# the workload group's ingress names the ALB, which is a cycle if both are inline.
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  for_each          = toset(var.allowed_ingress_cidrs)
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from the allowed CIDRs (redirects to HTTPS at the listener)"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  for_each          = toset(var.allowed_ingress_cidrs)
  security_group_id = aws_security_group.alb.id
  description       = "HTTPS from the allowed CIDRs"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_egress_rule" "alb_to_workload" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Forward to the workload security group only"
  from_port                    = var.application_port
  to_port                      = var.application_port
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.workload.id
}

resource "aws_security_group" "workload" {
  name        = "${local.name_prefix}-workload"
  description = "Application workloads (k8s nodes / ECS Fargate tasks) in the private subnets"
  vpc_id      = aws_vpc.this.id

  ingress {
    description     = "Application traffic from the ALB"
    from_port       = var.application_port
    to_port         = var.application_port
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  # Egress left open: workloads call Stellar RPC/Horizon and pull images, and
  # reach the internet through the NAT gateways above. Restricting egress here
  # without a full egress allowlist would break outbound contract calls.

  tags = {
    Name = "${local.name_prefix}-workload"
  }
}

# --- VPC Flow Logs ---
# Confirmed enabled by default (var.enable_flow_logs defaults to true in
# variables.tf), not merely planned: the resources below are created
# whenever a caller doesn't explicitly pass enable_flow_logs = false.

resource "aws_flow_log" "this" {
  count                = var.enable_flow_logs ? 1 : 0
  vpc_id               = aws_vpc.this.id
  traffic_type         = "ALL"
  iam_role_arn         = aws_iam_role.flow_log[0].arn
  log_destination      = aws_cloudwatch_log_group.flow_log[0].arn
  log_destination_type = "cloud-watch-logs"

  tags = {
    Name = "${local.name_prefix}-flow-log"
  }
}

resource "aws_cloudwatch_log_group" "flow_log" {
  count             = var.enable_flow_logs ? 1 : 0
  name              = "/aws/vpc/flow-log/${local.name_prefix}"
  retention_in_days = 30
}

data "aws_iam_policy_document" "flow_log_assume" {
  count = var.enable_flow_logs ? 1 : 0
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_log" {
  count              = var.enable_flow_logs ? 1 : 0
  name               = "${local.name_prefix}-flow-log-role"
  assume_role_policy = data.aws_iam_policy_document.flow_log_assume[0].json
}

data "aws_iam_policy_document" "flow_log_permissions" {
  count = var.enable_flow_logs ? 1 : 0
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    # Scoped to this VPC's own flow-log group (and its streams) instead of
    # "*", so the flow-log role can't read/write CloudWatch Logs data
    # belonging to any other log group in the account.
    resources = [
      aws_cloudwatch_log_group.flow_log[0].arn,
      "${aws_cloudwatch_log_group.flow_log[0].arn}:*",
    ]
  }
}

resource "aws_iam_role_policy" "flow_log" {
  count  = var.enable_flow_logs ? 1 : 0
  name   = "${local.name_prefix}-flow-log-policy"
  role   = aws_iam_role.flow_log[0].id
  policy = data.aws_iam_policy_document.flow_log_permissions[0].json
}
