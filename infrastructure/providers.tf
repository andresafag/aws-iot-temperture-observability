terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    # Populate these values via -backend-config flags or a backend.hcl file:
    #   terraform init \
    #     -backend-config="bucket=<your-tfstate-bucket>" \
    #     -backend-config="key=prometheus-iot/terraform.tfstate" \
    #     -backend-config="region=us-east-1" \
    #     -backend-config="encrypt=true"
    bucket  = "iot-temperature-bucket-tfstate"
    key     = "prometheus-iot/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = var.environment
      Project     = var.project_name
      ManagedBy   = "Terraform"
    }
  }
}
