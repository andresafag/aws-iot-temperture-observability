# ---------------------------------------------------------------------------
# Data Sources
# ---------------------------------------------------------------------------
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
}

# ---------------------------------------------------------------------------
# VPC
# ---------------------------------------------------------------------------
module "vpc" {
  source = "./modules/vpc"

  project_name         = var.project_name
  environment          = var.environment
  vpc_cidr             = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  aws_region           = var.aws_region
}

# ---------------------------------------------------------------------------
# ECR
# ---------------------------------------------------------------------------
module "ecr" {
  source = "./modules/ecr"

  project_name = var.project_name
  environment  = var.environment
}

# ---------------------------------------------------------------------------
# IoT Core
# ---------------------------------------------------------------------------
module "iot" {
  source = "./modules/iot"

  project_name    = var.project_name
  environment     = var.environment
  iot_thing_name  = var.iot_thing_name
  iot_policy_name = var.iot_policy_name
}

# ---------------------------------------------------------------------------
# CloudWatch Alarms + IAM policy
# ---------------------------------------------------------------------------
module "cloudwatch" {
  source = "./modules/cloudwatch"

  project_name             = var.project_name
  environment              = var.environment
  iot_connected_threshold  = var.iot_connected_threshold
  alarm_evaluation_periods = var.alarm_evaluation_periods
  alarm_period_seconds     = var.alarm_period_seconds
  aws_region               = var.aws_region
  account_id               = local.account_id
}

# ---------------------------------------------------------------------------
# Security Groups
# ---------------------------------------------------------------------------
module "security_groups" {
  source = "./modules/security-groups"

  project_name = var.project_name
  environment  = var.environment
  vpc_id       = module.vpc.vpc_id
}

# ---------------------------------------------------------------------------
# ECS Fargate (Prometheus + CloudWatch Exporter)
# ---------------------------------------------------------------------------
module "ecs" {
  source = "./modules/ecs"

  project_name              = var.project_name
  environment               = var.environment
  aws_region                = var.aws_region
  ecs_cluster_name          = var.ecs_cluster_name
  ecs_task_cpu              = var.ecs_task_cpu
  ecs_task_memory           = var.ecs_task_memory
  ecs_service_desired_count = var.ecs_service_desired_count
  private_subnet_ids        = module.vpc.private_subnet_ids
  ecs_security_group_id     = module.security_groups.ecs_security_group_id
  cloudwatch_exporter_image = module.ecr.repository_url
  prometheus_image          = var.prometheus_image
  cloudwatch_policy_arn     = module.cloudwatch.cloudwatch_read_policy_arn
  account_id                = local.account_id
}
