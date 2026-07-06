output "cloudwatch_read_policy_arn" {
  description = "ARN of the IAM policy that allows reading CloudWatch metrics"
  value       = aws_iam_policy.cloudwatch_read.arn
}

output "cloudwatch_read_policy_name" {
  description = "Name of the IAM policy that allows reading CloudWatch metrics"
  value       = aws_iam_policy.cloudwatch_read.name
}

output "iot_alarm_arn" {
  description = "ARN of the IoT connected alarm"
  value       = aws_cloudwatch_metric_alarm.iot_connected.arn
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic for IoT alarms"
  value       = aws_sns_topic.iot_alarms.arn
}
