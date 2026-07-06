# terraform.tfvars
# -----------------------------------------------------------------------
# Example non-sensitive variable values for the prometheus-iot project.
# Copy this file to terraform.tfvars and adjust to your environment.
#
# NEVER commit secrets or account IDs to source control.
# Use environment variables (TF_VAR_*) or a secrets manager for sensitive
# values.
# -----------------------------------------------------------------------

# ----------------------------
# Global
# ----------------------------
aws_region   = "us-east-1"
environment  = "dev"
project_name = "prometheus-iot"

# ----------------------------
# VPC
# ----------------------------
vpc_cidr = "10.0.0.0/16"

public_subnet_cidrs = [
  "10.0.1.0/24",
  "10.0.2.0/24",
]

private_subnet_cidrs = [
  "10.0.101.0/24",
  "10.0.102.0/24",
]

# ----------------------------
# IoT Core
# ----------------------------
iot_thing_name  = "iot-sensor-device"
iot_policy_name = "iot-sensor-policy"

# ----------------------------
# ECS Fargate
# ----------------------------
ecs_cluster_name          = "prometheus-cluster"
ecs_task_cpu              = 512   # 0.5 vCPU
ecs_task_memory           = 1024  # 1 GB
ecs_service_desired_count = 1
prometheus_image          = "prom/prometheus:v2.51.2"  # pin to a specific version in production
# Replace with your actual ECR repo URI (run: aws ecr describe-repositories)
cloudwatch_exporter_image = "<YOUR_ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/prometheus-iot-dev-cloudwatch-exporter"

# ----------------------------
# CloudWatch Alarms
# ----------------------------
iot_connected_threshold  = 100
alarm_evaluation_periods = 1
alarm_period_seconds     = 300
