# ---------------------------------------------------------------------------
# Security Groups Module
# ECS task security group: Prometheus UI (9090) + exporter (9106) + HTTPS egress
# ---------------------------------------------------------------------------

resource "aws_security_group" "ecs_tasks" {
  name        = "${var.project_name}-${var.environment}-ecs-tasks-sg"
  description = "Security group for ECS Fargate tasks running Prometheus + CloudWatch Exporter"
  vpc_id      = var.vpc_id

  # ------------------------------------------------------------------
  # Inbound – Prometheus UI (optional, for direct access / ALB)
  # ------------------------------------------------------------------
  ingress {
    description = "Prometheus UI"
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    self        = true # only allow traffic from within the same SG
  }

  # ------------------------------------------------------------------
  # Inbound – CloudWatch Exporter metrics endpoint
  # Self-referencing allows Prometheus (same task) to scrape the exporter
  # ------------------------------------------------------------------
  ingress {
    description = "CloudWatch Exporter metrics"
    from_port   = 9106
    to_port     = 9106
    protocol    = "tcp"
    self        = true
  }

  # ------------------------------------------------------------------
  # Outbound – HTTPS only (ECR, CloudWatch, IoT endpoints)
  # ------------------------------------------------------------------
  egress {
    description = "HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # ------------------------------------------------------------------
  # Outbound – HTTP (needed to pull prom/prometheus:latest from Docker Hub
  # via NAT; remove if using a VPC endpoint mirror)
  # ------------------------------------------------------------------
  egress {
    description = "HTTP (Docker Hub image pull)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-ecs-tasks-sg"
  }
}
