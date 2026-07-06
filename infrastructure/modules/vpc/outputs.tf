output "vpc_id" {
  description = "ID of the created VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "List of public subnet IDs"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

output "nat_gateway_id" {
  description = "ID of the NAT Gateway"
  value       = aws_nat_gateway.main.id
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.main.id
}

output "vpc_endpoint_s3_id" {
  description = "ID of the S3 gateway VPC endpoint"
  value       = aws_vpc_endpoint.s3.id
}

output "vpc_endpoint_ecr_api_id" {
  description = "ID of the ECR API interface VPC endpoint"
  value       = aws_vpc_endpoint.ecr_api.id
}

output "vpc_endpoint_ecr_dkr_id" {
  description = "ID of the ECR DKR interface VPC endpoint"
  value       = aws_vpc_endpoint.ecr_dkr.id
}

output "vpc_endpoint_logs_id" {
  description = "ID of the CloudWatch Logs interface VPC endpoint"
  value       = aws_vpc_endpoint.logs.id
}

output "vpc_endpoint_monitoring_id" {
  description = "ID of the CloudWatch Monitoring interface VPC endpoint"
  value       = aws_vpc_endpoint.monitoring.id
}

output "vpc_endpoint_sg_id" {
  description = "ID of the security group attached to all interface VPC endpoints"
  value       = aws_security_group.vpc_endpoints.id
}
