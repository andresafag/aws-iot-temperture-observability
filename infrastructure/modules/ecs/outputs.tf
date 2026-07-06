output "cluster_id" {
  description = "ID of the ECS cluster"
  value       = aws_ecs_cluster.main.id
}

output "cluster_arn" {
  description = "ARN of the ECS cluster"
  value       = aws_ecs_cluster.main.arn
}

output "cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.main.name
}

output "service_name" {
  description = "Name of the ECS service"
  value       = aws_ecs_service.prometheus.name
}

output "service_id" {
  description = "ID of the ECS service"
  value       = aws_ecs_service.prometheus.id
}

output "task_definition_arn" {
  description = "ARN of the task definition (latest revision)"
  value       = aws_ecs_task_definition.prometheus.arn
}

output "task_execution_role_arn" {
  description = "ARN of the ECS task execution IAM role"
  value       = aws_iam_role.task_execution.arn
}

output "task_role_arn" {
  description = "ARN of the ECS task IAM role"
  value       = aws_iam_role.task.arn
}

output "cloudwatch_exporter_log_group" {
  description = "CloudWatch log group name for the CloudWatch Exporter container"
  value       = aws_cloudwatch_log_group.cloudwatch_exporter.name
}

output "prometheus_log_group" {
  description = "CloudWatch log group name for the Prometheus container"
  value       = aws_cloudwatch_log_group.prometheus.name
}
