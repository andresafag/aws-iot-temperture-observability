# IoT Temperature Monitoring — Infrastructure

A fully serverless observability stack on AWS that collects IoT device telemetry from AWS IoT Core, exposes it as Prometheus metrics, and stores them in a self-contained time-series database — all running on ECS Fargate with zero EC2 instances to manage.

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│                          AWS IoT Core                               │
│                                                                     │
│  IoT Device (X.509 mTLS)  ──MQTT──►  Thing: iot-sensor-device      │
│                                       Policy: least-privilege       │
│                                       Topic: iot-sensor-device/*    │
└──────────────────────────────┬──────────────────────────────────────┘
                               │  Publishes metrics to AWS/IoT namespace
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                         Amazon CloudWatch                           │
│                                                                     │
│  Namespace: AWS/IoT                                                 │
│  Metrics: Connect.*, PublishIn.*, PublishOut.*, Subscribe.*,        │
│           RuleExecution.*, *.Bytes                                  │
│                                                                     │
│  Alarms ──► SNS Topic ──► (email / webhook / PagerDuty)            │
└──────────────────────────────┬──────────────────────────────────────┘
                               │  GetMetricData (every 60s)
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│              ECS Fargate Task  (awsvpc, private subnets)            │
│                                                                     │
│  ┌──────────────────────────┐    scrape     ┌───────────────────┐  │
│  │  CloudWatch Exporter     │◄──localhost:──│   Prometheus      │  │
│  │  prom/cloudwatch-exporter│   9106        │   :9090           │  │
│  │  /config/config.yml      │               │   15s TSDB        │  │
│  │  port: 9106              │               │   retention       │  │
│  └──────────────────────────┘               └───────────────────┘  │
│                                                                     │
│  Both containers share a single network namespace (Fargate awsvpc)  │
└──────────────────────────┬──────────────────────────────────────────┘
                           │  awslogs driver
                           ▼
              CloudWatch Logs  /ecs/prometheus-iot-dev/*
```

---

## Data Flow

### 1. Device → IoT Core

The sensor device authenticates to AWS IoT Core using mutual TLS (mTLS) with an X.509 certificate provisioned by Terraform. The certificate is attached to an IoT Thing (`iot-sensor-device`) and bound to a least-privilege IoT policy that restricts the device to:

- `iot:Connect` on its own client ID
- `iot:Publish` / `iot:RetainPublish` on `iot-sensor-device/*`
- `iot:Subscribe` / `iot:Receive` on `iot-sensor-device/*`

The device cannot subscribe to other devices' topics, cannot connect with a different client ID, and cannot access any other AWS service. The private key and certificate PEM are exposed as sensitive Terraform outputs (`iot_private_key`, `iot_certificate_pem`) and must be provisioned onto the device out-of-band.

### 2. IoT Core → CloudWatch

AWS IoT Core automatically publishes protocol-level metrics to the `AWS/IoT` CloudWatch namespace at a 5-minute aggregation period. These are not application metrics — they are control-plane telemetry: connection attempts, authentication errors, message throughput, rule engine execution counts, and bytes transferred. No Lambda, Kinesis, or IoT Rule is required for this — CloudWatch ingestion is built into IoT Core.

### 3. CloudWatch → CloudWatch Exporter

The CloudWatch Exporter (running as a sidecar container in the Fargate task) polls the CloudWatch `GetMetricData` API on a 60-second interval. It is configured via `/config/config.yml` (baked into the Docker image at build time) to scrape the following metric groups, all without dimensional filters (account-level aggregates):

| Metric Group | Metrics |
|---|---|
| Connection | `Connect.Success`, `Connect.AuthError`, `Connect.ClientError`, `Connect.ServerError`, `Connect.Throttle` |
| Inbound Publish | `PublishIn.Success`, `PublishIn.AuthError`, `PublishIn.ClientError`, `PublishIn.ServerError`, `PublishIn.Throttle` |
| Outbound Publish | `PublishOut.Success`, `PublishOut.AuthError` |
| Subscribe | `Subscribe.Success`, `Subscribe.AuthError`, `Subscribe.Throttle`, `Unsubscribe.Success` |
| Rule Engine | `RuleExecution.Success`, `RuleExecution.Failure`, `RuleExecution.TopicMatch` |
| Bytes | `PublishIn.Bytes`, `PublishOut.Bytes` |

The exporter translates each CloudWatch metric into a Prometheus gauge, naming them following the pattern `aws_iot_<metric_name_snake_case>_sum`. A `metric_relabel_configs` rule in `prometheus.yml` strips the `aws_iot_` prefix, renaming metrics to `iot_*` for cleaner PromQL queries.

The ECS task role is granted `cloudwatch:GetMetricData`, `cloudwatch:GetMetricStatistics`, and `cloudwatch:ListMetrics` via an IAM policy (`prometheus-iot-dev-cloudwatch-read`). These permissions are scoped to `*` within the account since CloudWatch metric ARNs cannot be further restricted by namespace in IAM.

### 4. Prometheus Scrape

Prometheus scrapes the CloudWatch Exporter on `localhost:9106/metrics` every 60 seconds. Because both containers share a single Fargate task with `awsvpc` networking, they share a network namespace — `localhost` between them is valid and there is no inter-container network hop. The scrape interval intentionally matches the exporter's `metrics_collection_interval` to avoid scraping stale data.

Prometheus stores scraped data in its embedded TSDB at `/prometheus` (ephemeral Fargate storage). The UI is accessible on port 9090.

---

## Infrastructure Components

### VPC (`modules/vpc`)

A dedicated VPC (`10.0.0.0/16`) with:

- **2 public subnets** (`10.0.1.0/24`, `10.0.2.0/24`) across separate AZs — used by the NAT Gateway
- **2 private subnets** (`10.0.101.0/24`, `10.0.102.0/24`) — where ECS Fargate tasks run
- **Internet Gateway** attached to the VPC for public subnet routing
- **NAT Gateway** (single, in the first public subnet) for outbound internet access from private subnets (e.g., Docker Hub image pulls for `prom/prometheus`)
- **VPC Interface Endpoints** for `ecr.api`, `ecr.dkr`, `logs`, and `monitoring` — keeps ECR image pulls and CloudWatch API calls inside the AWS network, bypassing the NAT Gateway and reducing data transfer costs
- **VPC Gateway Endpoint** for S3 — ECR stores image layers in S3; this endpoint is required for `docker pull` to work from private subnets without NAT

The VPC endpoint security group allows inbound HTTPS (443) from the VPC CIDR only (`10.0.0.0/16`).

### ECR (`modules/ecr`)

A private ECR repository (`prometheus-iot-cloudwatch-exporter`) with:

- **AES-256 encryption at rest**
- **Scan on push** — images are automatically scanned for CVEs on every push
- **Lifecycle policy** — retains only the 10 most recent images to control storage costs

The CloudWatch Exporter image is built from `infrastructure/config/Dockerfile`, which is based on `prom/cloudwatch-exporter:latest` and bakes in `cloudwatch-exporter.yml` as `/config/config.yml`. The entrypoint of the upstream image is `java -jar /jar/cloudwatch_exporter.jar <port>`, so the container is started with `CMD ["/config/config.yml"]` — the port (9106) is already supplied by the entrypoint, and the config path is a positional argument.

### IoT Core (`modules/iot`)

Provisions the full device identity chain:

- **IoT Thing** with environment and project attributes
- **IoT Policy** enforcing least-privilege MQTT access scoped to the thing's client ID and topic prefix
- **X.509 Certificate** (auto-generated by AWS IoT CA) — active on creation
- **Policy-to-Certificate attachment** and **Certificate-to-Thing attachment**

The private key and certificate are one-time outputs. AWS does not store the private key after generation; it must be captured from `terraform output` immediately and stored securely.

### CloudWatch Alarms (`modules/cloudwatch`)

Two metric alarms on the `AWS/IoT` namespace, both publishing to an SNS topic (`prometheus-iot-dev-iot-alarms`):

| Alarm | Metric | Trigger |
|---|---|---|
| `iot-connected` | `Connect.Success` Sum | > 100 connections in a 5-minute window |
| `iot-publish-in` | `PublishIn.Success` Sum | > 100 messages in a 5-minute window |

`treat_missing_data = notBreaching` prevents alarms from firing during periods with no IoT activity (e.g., no devices connected). SNS topic subscriptions (email, HTTP endpoint) are not provisioned by Terraform and must be added manually or extended.

### Security Groups (`modules/security-groups`)

A single security group for the ECS tasks with:

- **Inbound 9090** (Prometheus UI) — self-referencing only (intra-SG traffic)
- **Inbound 9106** (CloudWatch Exporter) — self-referencing only
- **Outbound 443** — HTTPS to all destinations (AWS APIs via VPC endpoints + internet)
- **Outbound 80** — HTTP for Docker Hub image pulls via NAT

No inbound rules allow traffic from outside the security group. External access to the Prometheus UI requires ECS Exec + SSM port forwarding (see below).

### ECS Fargate (`modules/ecs`)

#### IAM

Two IAM roles with separate trust relationships:

- **Task Execution Role** (`ecs-execution-role`) — used by the ECS agent (not the containers). Grants `AmazonECSTaskExecutionRolePolicy` (ECR pull, CloudWatch Logs write) plus explicit ECR authorization token permissions.
- **Task Role** (`ecs-task-role`) — used by the running containers. Grants CloudWatch read (`GetMetricData`, `GetMetricStatistics`, `ListMetrics`) and SSM messages permissions (`ssmmessages:*`) for ECS Exec.

#### Task Definition

A single Fargate task definition (`prometheus-iot-dev-prometheus`) with:

- **CPU:** 512 units (0.5 vCPU)
- **Memory:** 1024 MiB
- **Network mode:** `awsvpc` — each task gets its own ENI and private IP
- **Container 1 — cloudwatch-exporter:**
  - Image from ECR (`prometheus-iot-cloudwatch-exporter:latest`)
  - Command: `["/config/config.yml"]` (positional arg to the Java entrypoint)
  - Health check: `java -version` — confirms the JVM is alive since the image contains no `wget`, `curl`, or `nc`
  - `startPeriod: 30s` to allow JVM and Jetty initialization
- **Container 2 — prometheus:**
  - Image: `prom/prometheus:v2.51.2` (pinned)
  - `dependsOn: cloudwatch-exporter HEALTHY` — Prometheus does not start until the exporter passes its health check, preventing scrape failures on cold start
  - Health check: `wget -qO- http://localhost:9090/-/healthy`

Both containers log to CloudWatch Logs via the `awslogs` driver:
- `/ecs/prometheus-iot-dev/cloudwatch-exporter`
- `/ecs/prometheus-iot-dev/prometheus`

Log groups have a 30-day retention policy.

#### ECS Service

- **Launch type:** FARGATE
- **Platform version:** LATEST
- **Desired count:** 1
- **Subnets:** private only (`assign_public_ip = false`)
- **ECS Exec:** enabled — allows `aws ecs execute-command` for shell access and SSM port forwarding
- `health_check_grace_period_seconds: 60` — gives the task time to pass health checks before the service scheduler considers it unhealthy

---

## Accessing Prometheus

The Fargate task runs in a private subnet with no public IP and no load balancer. Access to the Prometheus UI is via SSM Session Manager port forwarding, which creates an encrypted tunnel through the AWS Systems Manager control plane without requiring any inbound security group rules or a bastion host.

### Prerequisites

The AWS Session Manager plugin must be installed locally. It is a separate binary from the AWS CLI that the CLI delegates to when running `ssm start-session`.

### Port Forwarding

Get the current running task ID and its Prometheus container runtime ID:

```bash
# Get task ARN
aws ecs list-tasks \
  --cluster prometheus-cluster \
  --service-name prometheus-iot-dev-prometheus-svc \
  --region us-east-1

# Get container runtime ID
aws ecs describe-tasks \
  --cluster prometheus-cluster \
  --tasks <task-id> \
  --region us-east-1 \
  --query "tasks[0].containers[?name=='prometheus'].runtimeId"
```

Start the tunnel:

```bash
aws ssm start-session \
  --target "ecs:prometheus-cluster_<task-id>_<runtime-id>" \
  --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["9090"],"localPortNumber":["9090"]}' \
  --region us-east-1
```

Prometheus is then accessible at `http://localhost:9090`.

The SSM target format is `ecs:<cluster-name>_<task-id>_<container-runtime-id>`. The container runtime ID is the task ID concatenated with a container-specific suffix (e.g., `<task-id>-1819985369`). Task IDs and runtime IDs change on every new deployment.

---

## Terraform State

Remote state is configured via `backend.hcl` (S3 + DynamoDB). The backend is initialized with:

```bash
terraform init -backend-config=backend.hcl
```

The `lifecycle { ignore_changes = [desired_count] }` block on the ECS service prevents Terraform from reverting manual scaling operations. `task_definition` is intentionally **not** in `ignore_changes` — Terraform manages task definition updates.

---

## Key Design Decisions

**No ALB.** Prometheus is an internal observability tool, not a user-facing service. Putting it behind an ALB adds cost (~$16/month) and a public DNS entry for a UI that only operators need. SSM port forwarding provides the same access with zero additional infrastructure.

**Config baked into the image.** The CloudWatch Exporter config is copied into the Docker image at build time rather than mounted from S3, EFS, or SSM Parameter Store. This makes the image self-contained and eliminates runtime dependencies on external config sources. Changing the config requires a rebuild and redeploy, which is the correct forcing function for a change-controlled observability config.

**Sidecar pattern over separate tasks.** Running the CloudWatch Exporter and Prometheus in the same Fargate task ensures they share a network namespace, making the scrape target `localhost:9106` — no service discovery, no security group rules between them, no DNS resolution. The tradeoff is that they cannot be scaled independently, which is acceptable since neither is CPU/memory intensive at this scale.

**VPC endpoints over NAT for AWS APIs.** CloudWatch `GetMetricData`, ECR image pulls, and CloudWatch Logs writes all traverse VPC interface endpoints rather than the NAT Gateway. This keeps AWS API traffic on the private AWS backbone, reduces NAT data processing charges, and eliminates a class of network failures (NAT Gateway exhaustion, internet routing issues).

**Pinned Prometheus image, floating CloudWatch Exporter tag.** `prom/prometheus:v2.51.2` is pinned to prevent unexpected breaking changes in the query engine and storage format. The CloudWatch Exporter uses `:latest` because it is managed internally via ECR and the build process controls what `:latest` resolves to.
