output "thing_name" {
  description = "Name of the created IoT Thing"
  value       = aws_iot_thing.sensor.name
}

output "thing_arn" {
  description = "ARN of the created IoT Thing"
  value       = aws_iot_thing.sensor.arn
}

output "certificate_arn" {
  description = "ARN of the IoT certificate"
  value       = aws_iot_certificate.sensor.arn
}

output "certificate_pem" {
  description = "PEM-encoded IoT device certificate (store securely)"
  value       = aws_iot_certificate.sensor.certificate_pem
  sensitive   = true
}

output "private_key" {
  description = "PEM-encoded private key for the IoT certificate (store securely)"
  value       = aws_iot_certificate.sensor.private_key
  sensitive   = true
}

output "public_key" {
  description = "PEM-encoded public key for the IoT certificate"
  value       = aws_iot_certificate.sensor.public_key
  sensitive   = true
}

output "iot_policy_arn" {
  description = "ARN of the IoT policy"
  value       = aws_iot_policy.sensor.arn
}
