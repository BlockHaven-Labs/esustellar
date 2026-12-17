# Testnet environment — composes the shared storage and VPC modules with
# testnet-specific settings.

module "storage" {
  source = "../terraform/modules/storage"

  project_name = var.project_name
  environment  = "testnet"
}

data "aws_availability_zones" "available" {
  state = "available"
}

module "vpc" {
  source = "../terraform/modules/vpc"

  project_name          = var.project_name
  environment           = "testnet"
  vpc_cidr              = "10.0.0.0/16"
  availability_zones    = slice(data.aws_availability_zones.available.names, 0, 2)
  public_subnet_cidrs   = [for index in range(2) : cidrsubnet("10.0.0.0/16", 8, index)]
  private_subnet_cidrs  = [for index in range(2) : cidrsubnet("10.0.0.0/16", 8, index + 2)]
  # #1545: testnet deliberately trades AZ redundancy for cost with one NAT
  # gateway; production/staging use the module default (one per AZ).
  nat_gateway_count     = 1
  enable_flow_logs      = true
  allowed_ingress_cidrs = var.allowed_ingress_cidrs
}

# ── Stellar Testnet RPC access ──────────────────────────────────────────────

resource "aws_ssm_parameter" "stellar_rpc_url" {
  name        = "/${var.project_name}/testnet/stellar-rpc-url"
  description = "Stellar testnet RPC endpoint"
  type        = "String"
  value       = var.stellar_rpc_url

  tags = module.storage.common_tags
}

resource "aws_ssm_parameter" "stellar_network_passphrase" {
  name        = "/${var.project_name}/testnet/stellar-network-passphrase"
  description = "Stellar testnet network passphrase"
  type        = "String"
  value       = "Test Suggested Ledger ; October 2022"

  tags = module.storage.common_tags
}

# ── ECS Fargate for web app ────────────────────────────────────────────────

resource "aws_ecs_cluster" "web" {
  name = "${var.project_name}-testnet-web"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = module.storage.common_tags
}

# Fargate needs an execution role to resolve `secrets` and write awslogs.
resource "aws_iam_role" "web_execution" {
  name = "${var.project_name}-testnet-web-execution"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "web_execution" {
  role       = aws_iam_role.web_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "web_execution_parameters" {
  name = "read-stellar-parameters"
  role = aws_iam_role.web_execution.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = ["ssm:GetParameters"]
      Resource = [
        aws_ssm_parameter.stellar_rpc_url.arn,
        aws_ssm_parameter.stellar_network_passphrase.arn,
      ]
    }]
  })
}

resource "aws_ecs_task_definition" "web" {
  family                   = "${var.project_name}-testnet-web"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.web_execution.arn

  container_definitions = jsonencode([
    {
      name      = "web"
      image     = var.web_image
      essential = true

      portMappings = [
        {
          containerPort = 3000
          hostPort      = 3000
          protocol      = "tcp"
        }
      ]

      environment = [
        { name = "NEXT_PUBLIC_STELLAR_NETWORK", value = "testnet" },
        { name = "NEXT_TELEMETRY_DISABLED", value = "1" },
      ]

      secrets = [
        {
          name      = "STELLAR_RPC_URL"
          valueFrom = aws_ssm_parameter.stellar_rpc_url.arn
        },
        {
          name      = "STELLAR_NETWORK_PASSPHRASE"
          valueFrom = aws_ssm_parameter.stellar_network_passphrase.arn
        },
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = "/ecs/${var.project_name}-testnet-web"
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  tags = module.storage.common_tags
}

resource "aws_ecs_service" "web" {
  name            = "${var.project_name}-testnet-web"
  cluster         = aws_ecs_cluster.web.id
  task_definition = aws_ecs_task_definition.web.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets         = module.vpc.private_subnet_ids
    security_groups = [aws_security_group.web.id]
  }

  tags = module.storage.common_tags
}

resource "aws_security_group" "web" {
  name_prefix = "${var.project_name}-testnet-web-"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = var.allowed_ingress_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(module.storage.common_tags, { Name = "${var.project_name}-testnet-web-sg" })
}

# ── CloudWatch Logs ────────────────────────────────────────────────────────

resource "aws_cloudwatch_log_group" "web" {
  name              = "/ecs/${var.project_name}-testnet-web"
  retention_in_days = 14

  tags = module.storage.common_tags
}

# ── Outputs ────────────────────────────────────────────────────────────────

output "ecs_cluster_arn" {
  value = aws_ecs_cluster.web.arn
}

output "ecs_service_name" {
  value = aws_ecs_service.web.name
}

output "stellar_rpc_url_ssm" {
  value = aws_ssm_parameter.stellar_rpc_url.name
}
