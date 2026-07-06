# ---------------------------------------------------------------------------
# Root Outputs
# Aggregates the most important values from all child modules.
# Access with: terraform output <name>
#              terraform output -json   (all at once)
# ---------------------------------------------------------------------------

# ---------- VPC ----------
output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = module.vpc.private_subnet_ids
}

output "vpc_endpoint_s3_id" {
  description = "ID of the S3 gateway VPC endpoint"
  value       = module.vpc.vpc_endpoint_s3_id
}

output "vpc_endpoint_ecr_api_id" {
  description = "ID of the ECR API interface VPC endpoint"
  value       = module.vpc.vpc_endpoint_ecr_api_id
}

output "vpc_endpoint_ecr_dkr_id" {
  description = "ID of the ECR DKR interface VPC endpoint"
  value       = module.vpc.vpc_endpoint_ecr_dkr_id
}

output "vpc_endpoint_logs_id" {
  description = "ID of the CloudWatch Logs VPC endpoint"
  value       = module.vpc.vpc_endpoint_logs_id
}

output "vpc_endpoint_monitoring_id" {
  description = "ID of the CloudWatch Monitoring VPC endpoint"
  value       = module.vpc.vpc_endpoint_monitoring_id
}

# ---------- ECR ----------
output "ecr_repository_url" {
  description = "Full ECR repository URL – use this as the image URI when building and pushing"
  value       = module.ecr.repository_url
}

output "ecr_repository_name" {
  description = "ECR repository name"
  value       = module.ecr.repository_name
}

# ---------- IoT ----------
output "iot_thing_name" {
  description = "Name of the created IoT Thing"
  value       = module.iot.thing_name
}

output "iot_thing_arn" {
  description = "ARN of the IoT Thing"
  value       = module.iot.thing_arn
}

output "iot_certificate_arn" {
  description = "ARN of the IoT X.509 certificate"
  value       = module.iot.certificate_arn
}

output "iot_certificate_pem" {
  description = "PEM-encoded IoT device certificate – save to a file for use on the device"
  value       = module.iot.certificate_pem
  sensitive   = true
}

output "iot_private_key" {
  description = "PEM-encoded IoT private key – save to a file for use on the device"
  value       = module.iot.private_key
  sensitive   = true
}

# ---------- CloudWatch ----------
output "sns_topic_arn" {
  description = "ARN of the SNS topic used for IoT CloudWatch alarm notifications"
  value       = module.cloudwatch.sns_topic_arn
}

output "iot_alarm_arn" {
  description = "ARN of the IoT connected-devices CloudWatch alarm"
  value       = module.cloudwatch.iot_alarm_arn
}

output "cloudwatch_read_policy_arn" {
  description = "ARN of the IAM policy granting CloudWatch read access to the ECS task"
  value       = module.cloudwatch.cloudwatch_read_policy_arn
}

# ---------- Security Groups ----------
output "ecs_security_group_id" {
  description = "ID of the ECS tasks security group"
  value       = module.security_groups.ecs_security_group_id
}

# ---------- ECS ----------
output "ecs_cluster_name" {
  description = "Name of the ECS Fargate cluster"
  value       = module.ecs.cluster_name
}

output "ecs_cluster_arn" {
  description = "ARN of the ECS Fargate cluster"
  value       = module.ecs.cluster_arn
}

output "ecs_service_name" {
  description = "Name of the ECS service running Prometheus + CloudWatch Exporter"
  value       = module.ecs.service_name
}

output "ecs_task_definition_arn" {
  description = "ARN of the latest ECS task definition revision"
  value       = module.ecs.task_definition_arn
}

output "ecs_task_execution_role_arn" {
  description = "ARN of the ECS task execution IAM role"
  value       = module.ecs.task_execution_role_arn
}

output "ecs_task_role_arn" {
  description = "ARN of the ECS task IAM role (used by containers at runtime)"
  value       = module.ecs.task_role_arn
}

output "prometheus_log_group" {
  description = "CloudWatch log group for the Prometheus container"
  value       = module.ecs.prometheus_log_group
}

output "cloudwatch_exporter_log_group" {
  description = "CloudWatch log group for the CloudWatch Exporter container"
  value       = module.ecs.cloudwatch_exporter_log_group
}
