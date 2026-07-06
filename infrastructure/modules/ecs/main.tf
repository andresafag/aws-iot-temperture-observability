# ---------------------------------------------------------------------------
# ECS Module
# Fargate cluster running Prometheus + CloudWatch Exporter (sidecar pattern)
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# CloudWatch Log Groups
# ---------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "cloudwatch_exporter" {
  name              = "/ecs/${var.project_name}-${var.environment}/cloudwatch-exporter"
  retention_in_days = 30

  tags = {
    Name = "${var.project_name}-${var.environment}-cloudwatch-exporter-logs"
  }
}

resource "aws_cloudwatch_log_group" "prometheus" {
  name              = "/ecs/${var.project_name}-${var.environment}/prometheus"
  retention_in_days = 30

  tags = {
    Name = "${var.project_name}-${var.environment}-prometheus-logs"
  }
}

# ---------------------------------------------------------------------------
# IAM – Task Execution Role
# Used by ECS agent to pull images from ECR and write logs to CloudWatch
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "ecs_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "task_execution" {
  name               = "${var.project_name}-${var.environment}-ecs-execution-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume_role.json

  tags = {
    Name = "${var.project_name}-${var.environment}-ecs-execution-role"
  }
}

resource "aws_iam_role_policy_attachment" "task_execution_managed" {
  role       = aws_iam_role.task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Allow task execution role to pull from ECR (already covered by managed policy above)
# but explicitly add ECR token permission for private repos
data "aws_iam_policy_document" "ecr_pull" {
  statement {
    sid    = "ECRGetAuthToken"
    effect = "Allow"
    actions = [
      "ecr:GetAuthorizationToken",
      "ecr:BatchCheckLayerAvailability",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "ecr_pull" {
  name   = "ecr-pull"
  role   = aws_iam_role.task_execution.id
  policy = data.aws_iam_policy_document.ecr_pull.json
}

# ---------------------------------------------------------------------------
# IAM – Task Role
# Used by the containers themselves to call AWS APIs (CloudWatch read)
# ---------------------------------------------------------------------------
resource "aws_iam_role" "task" {
  name               = "${var.project_name}-${var.environment}-ecs-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume_role.json

  tags = {
    Name = "${var.project_name}-${var.environment}-ecs-task-role"
  }
}

resource "aws_iam_role_policy_attachment" "task_cloudwatch" {
  role       = aws_iam_role.task.name
  policy_arn = var.cloudwatch_policy_arn
}

resource "aws_iam_role_policy" "ecs_exec_ssm" {
  name = "ecs-exec-ssm"
  role = aws_iam_role.task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel",
        ]
        Resource = "*"
      }
    ]
  })
}


resource "aws_ecs_cluster" "main" {
  name = var.ecs_cluster_name

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name = var.ecs_cluster_name
  }
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name       = aws_ecs_cluster.main.name
  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    base              = 1
    weight            = 100
    capacity_provider = "FARGATE"
  }
}

# ---------------------------------------------------------------------------
# Task Definition – sidecar pattern
# Container 1: cloudwatch-exporter  (port 9106)
# Container 2: prometheus            (port 9090) scrapes localhost:9106
# ---------------------------------------------------------------------------
resource "aws_ecs_task_definition" "prometheus" {
  family                   = "${var.project_name}-${var.environment}-prometheus"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.ecs_task_cpu
  memory                   = var.ecs_task_memory
  execution_role_arn       = aws_iam_role.task_execution.arn
  task_role_arn            = aws_iam_role.task.arn

  container_definitions = jsonencode([
    # ------------------------------------------------------------------
    # Container 1 – CloudWatch Exporter
    # ------------------------------------------------------------------
    {
      name      = "cloudwatch-exporter"
      image     = "${var.cloudwatch_exporter_image}:latest"
      essential = true

      portMappings = [
        {
          containerPort = 9106
          protocol      = "tcp"
        }
      ]

      environment = [
        {
          name  = "AWS_REGION"
          value = var.aws_region
        }
      ]

      # The cloudwatch_exporter entrypoint is:
      #   java -jar /jar/cloudwatch_exporter.jar <port>
      # The config path is passed as a positional argument, not a --flag.
      # command here overrides CMD; the ENTRYPOINT already supplies the port.
      command = ["/config/config.yml"]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.cloudwatch_exporter.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "cloudwatch-exporter"
        }
      }

      healthCheck = {
        command     = ["CMD-SHELL", "java -version 2>/dev/null || exit 1"]
        interval    = 30
        timeout     = 10
        retries     = 3
        startPeriod = 30
      }
    },

    # ------------------------------------------------------------------
    # Container 2 – Prometheus
    # ------------------------------------------------------------------
    {
      name      = "prometheus"
      image     = var.prometheus_image
      essential = true

      portMappings = [
        {
          containerPort = 9090
          protocol      = "tcp"
        }
      ]

      # prometheus.yml is baked into the image at /etc/prometheus/prometheus.yml
      # It scrapes localhost:9106 for CloudWatch Exporter metrics
      command = [
        "--config.file=/etc/prometheus/prometheus.yml",
        "--storage.tsdb.path=/prometheus",
        "--web.console.libraries=/usr/share/prometheus/console_libraries",
        "--web.console.templates=/usr/share/prometheus/consoles",
        "--web.enable-lifecycle"
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.prometheus.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "prometheus"
        }
      }

      healthCheck = {
        command     = ["CMD-SHELL", "wget -qO- http://localhost:9090/-/healthy || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 20
      }

      # Prometheus must start after the exporter is healthy
      dependsOn = [
        {
          containerName = "cloudwatch-exporter"
          condition     = "HEALTHY"
        }
      ]
    }
  ])

  tags = {
    Name = "${var.project_name}-${var.environment}-prometheus-task"
  }
}

# ---------------------------------------------------------------------------
# ECS Fargate Service
# ---------------------------------------------------------------------------
resource "aws_ecs_service" "prometheus" {
  name                               = "${var.project_name}-${var.environment}-prometheus-svc"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.prometheus.arn
  desired_count                      = var.ecs_service_desired_count
  launch_type                        = "FARGATE"
  platform_version                   = "LATEST"
  health_check_grace_period_seconds  = 60
  force_new_deployment               = true
  enable_execute_command             = true

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [var.ecs_security_group_id]
    assign_public_ip = false # tasks in private subnets; reach ECR via NAT
  }

  # Prevent Terraform from replacing the service on every apply
  lifecycle {
    ignore_changes = [task_definition, desired_count]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-prometheus-svc"
  }

  depends_on = [
    aws_iam_role_policy_attachment.task_execution_managed,
    aws_iam_role_policy_attachment.task_cloudwatch,
  ]
}
