output "repository_url" {
  description = "Full ECR repository URL (used as the image URI in ECS task definitions)"
  value       = aws_ecr_repository.cloudwatch_exporter.repository_url
}

output "repository_name" {
  description = "Name of the ECR repository"
  value       = aws_ecr_repository.cloudwatch_exporter.name
}

output "repository_arn" {
  description = "ARN of the ECR repository"
  value       = aws_ecr_repository.cloudwatch_exporter.arn
}
