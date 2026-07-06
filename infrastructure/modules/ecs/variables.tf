variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "aws_region" {
  description = "AWS region where the ECS service will run"
  type        = string
}

variable "account_id" {
  description = "AWS account ID"
  type        = string
}

variable "ecs_cluster_name" {
  description = "Name of the ECS Fargate cluster"
  type        = string
  default     = "prometheus-cluster"
}

variable "ecs_task_cpu" {
  description = "CPU units for the Fargate task (256, 512, 1024, 2048, 4096)"
  type        = number
  default     = 512
}

variable "ecs_task_memory" {
  description = "Memory (MiB) for the Fargate task"
  type        = number
  default     = 1024
}

variable "ecs_service_desired_count" {
  description = "Desired number of running task instances"
  type        = number
  default     = 1
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs where ECS tasks will be launched"
  type        = list(string)
}

variable "ecs_security_group_id" {
  description = "ID of the security group to attach to ECS tasks"
  type        = string
}

variable "cloudwatch_exporter_image" {
  description = "Full ECR repository URL for the CloudWatch Exporter image (without tag)"
  type        = string
}

variable "prometheus_image" {
  description = "Docker image for Prometheus"
  type        = string
  default     = "prom/prometheus:latest"
}

variable "cloudwatch_policy_arn" {
  description = "ARN of the IAM policy that grants CloudWatch read permissions to the task role"
  type        = string
}
