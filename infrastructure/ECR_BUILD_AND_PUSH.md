# ECR Image Build & Push Guide

## Prerequisites

| Tool | Min version | Install |
|------|-------------|---------|
| AWS CLI | v2 | https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html |
| Docker Desktop | 24+ | https://www.docker.com/products/docker-desktop |
| Terraform | 1.5+ | https://developer.hashicorp.com/terraform/downloads |

AWS credentials must have `ecr:GetAuthorizationToken`, `ecr:BatchCheckLayerAvailability`,
`ecr:CompleteLayerUpload`, `ecr:InitiateLayerUpload`, `ecr:PutImage`, and
`ecr:UploadLayerPart` permissions.

---

## Step 1 – Bootstrap the Terraform state bucket

Before running Terraform you need the S3 bucket referenced in `backend.hcl`.
Create it once (these commands are idempotent):

```bash
# Set your target region
export AWS_REGION=us-east-1
export TF_STATE_BUCKET="my-company-tfstate-$(aws sts get-caller-identity --query Account --output text)"

# Create the S3 bucket
aws s3api create-bucket \
  --bucket "$TF_STATE_BUCKET" \
  --region "$AWS_REGION" \
  --create-bucket-configuration LocationConstraint="$AWS_REGION"

# Enable versioning (protects against accidental state deletion)
aws s3api put-bucket-versioning \
  --bucket "$TF_STATE_BUCKET" \
  --versioning-configuration Status=Enabled

# Enable server-side encryption
aws s3api put-bucket-encryption \
  --bucket "$TF_STATE_BUCKET" \
  --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

# Block all public access
aws s3api put-public-access-block \
  --bucket "$TF_STATE_BUCKET" \
  --public-access-block-configuration \
    "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
```

Then update `infrastructure/backend.hcl` with your real bucket name.

---

## Step 2 – Deploy infrastructure with Terraform

```bash
cd infrastructure/

# Initialise – reads backend.hcl automatically
terraform init -backend-config=backend.hcl

# Validate
terraform validate

# Plan (review before applying)
terraform plan -out=tfplan

# Apply
terraform apply tfplan
```

After `apply` completes, capture the ECR repository URL:

```bash
export ECR_REPO_URL=$(terraform output -raw ecr_repository_url)
echo "ECR repo: $ECR_REPO_URL"
```

---

## Step 3 – Authenticate Docker to ECR

```bash
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin \
      "$(echo $ECR_REPO_URL | cut -d/ -f1)"
```

---

## Step 4 – Build the CloudWatch Exporter image

```bash
# Build from the config/ directory (Dockerfile + cloudwatch-exporter.yml)
cd infrastructure/config/

docker build \
  --platform linux/amd64 \
  -t cloudwatch-exporter:latest \
  .
```

> **Apple Silicon / Windows ARM users:** the `--platform linux/amd64` flag forces
> cross-compilation. Docker Desktop handles this automatically via QEMU emulation.

---

## Step 5 – Tag and push to ECR

```bash
# Tag
docker tag cloudwatch-exporter:latest "${ECR_REPO_URL}:latest"

# Optionally tag with a version/git SHA for traceability
GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "manual")
docker tag cloudwatch-exporter:latest "${ECR_REPO_URL}:${GIT_SHA}"

# Push both tags
docker push "${ECR_REPO_URL}:latest"
docker push "${ECR_REPO_URL}:${GIT_SHA}"
```

---

## Step 6 – Force a new ECS deployment

After pushing a new image, force Fargate to redeploy:

```bash
aws ecs update-service \
  --cluster prometheus-cluster \
  --service "prometheus-iot-dev-prometheus-svc" \
  --force-new-deployment \
  --region "$AWS_REGION"
```

---

## Step 7 – Verify

```bash
# Watch the service stabilise (Ctrl+C to exit)
aws ecs wait services-stable \
  --cluster prometheus-cluster \
  --services "prometheus-iot-dev-prometheus-svc" \
  --region "$AWS_REGION"

# Tail logs from CloudWatch Exporter container
aws logs tail "/ecs/prometheus-iot-dev/cloudwatch-exporter" \
  --follow \
  --region "$AWS_REGION"

# Tail logs from Prometheus container
aws logs tail "/ecs/prometheus-iot-dev/prometheus" \
  --follow \
  --region "$AWS_REGION"
```

---

## Updating the exporter config

1. Edit `infrastructure/config/cloudwatch-exporter.yml`
2. Rebuild and push (Steps 4–5)
3. Force a new deployment (Step 6)

No Terraform changes needed for config-only updates.

---

## Teardown

```bash
cd infrastructure/
terraform destroy
```

> The S3 state bucket is **not** managed by Terraform and must be deleted
> manually if no longer needed.
