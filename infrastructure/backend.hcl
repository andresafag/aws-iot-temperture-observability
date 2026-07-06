# backend.hcl
# -----------------------------------------------------------------------
# Backend configuration for S3 remote state.
# This file is intentionally NOT auto-loaded by Terraform – pass it
# explicitly at init time:
#
#   terraform init -backend-config=backend.hcl
#
# This pattern keeps backend settings out of providers.tf so the same
# code can target different environments by swapping backend.hcl files
# (e.g. backend-prod.hcl).
#
# DO NOT commit real bucket names / account IDs to public repositories.
# Add backend.hcl to .gitignore and manage values via CI/CD secrets.
# -----------------------------------------------------------------------

# S3 bucket that stores the Terraform state file.
# Must already exist before running `terraform init`.
# See ECR_BUILD_AND_PUSH.md Step 1 for the bootstrap commands.
bucket = "iot-temperature-bucket-tfstate "

# Path inside the bucket – use a unique key per environment.
key = "prometheus-iot/dev/terraform.tfstate"

# AWS region where the bucket lives (must match the bucket's region).
region = "us-east-1"

# Encrypt the state file at rest using SSE-S3.
encrypt = true
