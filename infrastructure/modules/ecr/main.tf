# ---------------------------------------------------------------------------
# ECR Module
# Creates the ECR repository for the CloudWatch Exporter image
# ---------------------------------------------------------------------------

resource "aws_ecr_repository" "cloudwatch_exporter" {
  name                 = "${var.project_name}-cloudwatch-exporter"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-cloudwatch-exporter"
  }
}

# ---------------------------------------------------------------------------
# Lifecycle policy: keep only the 10 most recent images to control storage cost
# ---------------------------------------------------------------------------
resource "aws_ecr_lifecycle_policy" "cloudwatch_exporter" {
  repository = aws_ecr_repository.cloudwatch_exporter.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 10
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
