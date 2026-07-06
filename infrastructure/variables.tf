variable "aws_region" {
  description = "AWS region where all resources will be deployed"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment (e.g. dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
  default     = "prometheus-iot"
}

# ---------- VPC ----------
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "List of CIDR blocks for public subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "List of CIDR blocks for private subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.101.0/24", "10.0.102.0/24"]
}

# ---------- IoT ----------
variable "iot_thing_name" {
  description = "Name of the AWS IoT Core Thing"
  type        = string
  default     = "iot-sensor-device"
}

variable "iot_policy_name" {
  description = "Name of the AWS IoT Core policy"
  type        = string
  default     = "iot-sensor-policy"
}

# ---------- ECS ----------
variable "ecs_cluster_name" {
  description = "Name of the ECS Fargate cluster"
  type        = string
  default     = "prometheus-cluster"
}

variable "ecs_task_cpu" {
  description = "CPU units for the Fargate task (1 vCPU = 1024)"
  type        = number
  default     = 512
}

variable "ecs_task_memory" {
  description = "Memory (MiB) for the Fargate task"
  type        = number
  default     = 1024
}

variable "ecs_service_desired_count" {
  description = "Desired number of running ECS task instances"
  type        = number
  default     = 1
}

variable "prometheus_image" {
  description = "Docker image for Prometheus"
  type        = string
  default     = "prom/prometheus:latest"
}

# ---------- CloudWatch ----------
variable "iot_connected_threshold" {
  description = "Alarm threshold for NumberOfThingsConnected metric"
  type        = number
  default     = 100
}

variable "alarm_evaluation_periods" {
  description = "Number of evaluation periods before alarm fires"
  type        = number
  default     = 1
}

variable "alarm_period_seconds" {
  description = "Period in seconds for CloudWatch alarm evaluation"
  type        = number
  default     = 300
}
