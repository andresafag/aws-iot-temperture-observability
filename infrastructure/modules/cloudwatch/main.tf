# ---------------------------------------------------------------------------
# CloudWatch Module
# IAM policy for reading CloudWatch metrics + alarms on IoT metrics
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# IAM Policy – CloudWatch read-only for the ECS task role
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "cloudwatch_read" {
  statement {
    sid    = "AllowCloudWatchMetricsRead"
    effect = "Allow"

    actions = [
      "cloudwatch:GetMetricData",
      "cloudwatch:GetMetricStatistics",
      "cloudwatch:ListMetrics",
    ]

    resources = ["*"]
  }
}

resource "aws_iam_policy" "cloudwatch_read" {
  name        = "${var.project_name}-${var.environment}-cloudwatch-read"
  description = "Allow ECS task to read CloudWatch metrics (IoT namespace)"
  policy      = data.aws_iam_policy_document.cloudwatch_read.json

  tags = {
    Name = "${var.project_name}-${var.environment}-cloudwatch-read"
  }
}

# ---------------------------------------------------------------------------
# SNS Topic for alarm notifications (optional – can wire an email subscription)
# ---------------------------------------------------------------------------
resource "aws_sns_topic" "iot_alarms" {
  name = "${var.project_name}-${var.environment}-iot-alarms"

  tags = {
    Name = "${var.project_name}-${var.environment}-iot-alarms"
  }
}

# ---------------------------------------------------------------------------
# CloudWatch Alarm – NumberOfThingsConnected exceeds threshold
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "iot_connected" {
  alarm_name          = "${var.project_name}-${var.environment}-iot-connected"
  alarm_description   = "Fires when the number of connected IoT Things exceeds ${var.iot_connected_threshold}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = var.alarm_evaluation_periods
  metric_name         = "Connect.Success"
  namespace           = "AWS/IoT"
  period              = var.alarm_period_seconds
  statistic           = "Sum"
  threshold           = var.iot_connected_threshold
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.iot_alarms.arn]
  ok_actions    = [aws_sns_topic.iot_alarms.arn]

  tags = {
    Name = "${var.project_name}-${var.environment}-iot-connected-alarm"
  }
}

# ---------------------------------------------------------------------------
# CloudWatch Alarm – PublishIn.Success rate (message throughput indicator)
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_metric_alarm" "iot_publish_in" {
  alarm_name          = "${var.project_name}-${var.environment}-iot-publish-in"
  alarm_description   = "Fires when IoT PublishIn.Success messages spike above threshold"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = var.alarm_evaluation_periods
  metric_name         = "PublishIn.Success"
  namespace           = "AWS/IoT"
  period              = var.alarm_period_seconds
  statistic           = "Sum"
  threshold           = var.iot_connected_threshold
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.iot_alarms.arn]

  tags = {
    Name = "${var.project_name}-${var.environment}-iot-publish-in-alarm"
  }
}
