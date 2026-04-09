# Farmlytics EKS Infrastructure — Implementation Documentation

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Architecture Diagram](#2-architecture-diagram)
3. [Technology Stack](#3-technology-stack)
4. [Directory Structure](#4-directory-structure)
5. [Terraform Modules](#5-terraform-modules)
6. [Networking Layer](#6-networking-layer)
7. [EKS Cluster](#7-eks-cluster)
8. [Application Layer](#8-application-layer)
9. [Data Pipeline](#9-data-pipeline)
10. [Monitoring Stack](#10-monitoring-stack)
11. [Kubernetes Manifests](#11-kubernetes-manifests)
12. [Configuration Reference](#12-configuration-reference)
13. [Deployment Guide](#13-deployment-guide)
14. [Operations Guide](#14-operations-guide)

---

## 1. Project Overview

**Farmlytics EKS Infrastructure** is a production-grade IoT cattle monitoring platform deployed on AWS EKS. It ingests real-time telemetry data (temperature, heartbeat, location) from cattle via MQTT, processes it through a serverless pipeline, stores it in DynamoDB, provides a REST API for querying, and monitors the entire system using a full Prometheus + Grafana + Alertmanager observability stack.

### Key Capabilities

| Capability | Implementation |
|---|---|
| IoT Data Ingestion | MQTT Broker → SQS → Lambda |
| Data Storage | DynamoDB (`FarmlyticsCattleTelemetry`) |
| REST API | API Gateway (HTTP) → Lambda |
| Container Workloads | EKS (`farmlytics-api`, `mqtt-broker`) |
| Monitoring | Prometheus + Grafana + Alertmanager (kube-prometheus-stack) |
| Observability | CloudWatch dashboards, alarms, custom pod alerts |

---

## 2. Architecture Diagram

```mermaid
graph TB
    MQTT[MQTT Broker\nEKS Pod] -->|publish| SQS[SQS Queue\nfarmlytics-eks-cluster-cattle-telemetry]
    SQS -->|trigger| TL[Lambda\ncattle-telemetry]
    TL -->|put_item| DDB[(DynamoDB\nFarmlyticsCattleTelemetry)]

    USER[External User] -->|HTTP GET /cattle?cattleId=| APIGW[API Gateway\nHTTP API]
    APIGW --> QL[Lambda\ncattle-query]
    QL -->|query| DDB

    subgraph EKS Cluster [EKS Cluster – farmlytics-eks-cluster]
        MQTT
        API[farmlytics-api\nDeployment]
        subgraph Monitoring [monitoring namespace]
            PROM[Prometheus]
            GRAF[Grafana]
            AM[Alertmanager]
            NE[Node Exporter]
            KSM[kube-state-metrics]
        end
    end

    PROM -->|scrape| API
    PROM -->|scrape| MQTT
    PROM -->|scrape| NE
    PROM -->|scrape| KSM
    PROM -->|fire alerts| AM
    GRAF -->|dashboards| PROM

    subgraph VPC [VPC 10.99.0.0/16]
        subgraph Public [Public Subnets /24]
            IGW[Internet Gateway]
            NAT[NAT Gateway]
            BAS[Bastion Host\noptional]
        end
        subgraph Private [Private Subnets /24]
            EKS Cluster
        end
    end

    ECR[ECR\nContainer Registry] -->|pull image| EKS Cluster
    S3[S3 Bucket] -.->|Lambda artifacts| TL
    S3 -.->|Lambda artifacts| QL
    CW[CloudWatch\nAlarms & Dashboards] -->|monitor| TL
    CW -->|monitor| QL
```

---

## 3. Technology Stack

### AWS Services

| Service | Purpose | Configuration |
|---|---|---|
| **EKS** | Kubernetes cluster | v1.33, `t4g.medium` nodes |
| **VPC** | Network isolation | `10.99.0.0/16`, IPv6 enabled |
| **ECR** | Container registry | Private, per-cluster |
| **DynamoDB** | Telemetry data store | `FarmlyticsCattleTelemetry` (PAY_PER_REQUEST) |
| **SQS** | Message queue | `farmlytics-eks-cluster-cattle-telemetry` |
| **Lambda** | Serverless compute | `cattle-telemetry` (ingest) + `cattle-query` (API) |
| **API Gateway** | HTTP REST API | HTTP API v2, `$default` stage |
| **S3** | Lambda artifact storage | Private bucket |
| **CloudWatch** | AWS-native monitoring | Alarms + dashboards |
| **IAM** | Identity & access | IRSA for Prometheus |

### Kubernetes / Helm

| Component | Chart / Image | Version |
|---|---|---|
| **kube-prometheus-stack** | `prometheus-community/helm-charts` | `67.4.0` |
| **Prometheus** | Built into chart | — |
| **Grafana** | Built into chart | — |
| **Alertmanager** | Built into chart | — |
| **Node Exporter** | Built into chart | — |
| **kube-state-metrics** | Built into chart | — |

### Terraform Providers

| Provider | Version | Purpose |
|---|---|---|
| `hashicorp/aws` | `~> 5.0` | All AWS resources |
| `hashicorp/helm` | `~> 2.0` | Deploy kube-prometheus-stack |
| `hashicorp/kubernetes` | `~> 2.0` | Kubernetes namespace |
| `hashicorp/tls` | `~> 4.0` | OIDC certificate thumbprint |
| `hashicorp/archive` | `~> 2.0` | Lambda ZIP packaging |

---

## 4. Directory Structure

```
farmlytics-eks-infra/
├── main.tf                         # Root module — wires all modules together
├── variables.tf                    # All input variable declarations
├── outputs.tf                      # Root outputs (cluster endpoint, URLs, etc.)
├── terraform.tfvars                # Environment values
├── versions.tf                     # Provider requirements & configurations
├── backend.tf                      # Remote state backend (optional)
│
├── modules/
│   ├── vpc/                        # VPC with DNS support + IPv6
│   ├── subnets/                    # Public, private-app, private-db subnets
│   ├── gateways/                   # Internet Gateway + NAT Gateway + EIP
│   ├── routing/                    # Route tables for public/private/db subnets
│   ├── bastion/                    # Optional SSH bastion host (t4g.micro)
│   ├── ecr/                        # Elastic Container Registry
│   ├── eks-cluster/                # EKS control plane + IAM + security groups
│   ├── eks-node-group/             # Managed node group (t4g.medium)
│   ├── s3/                         # S3 bucket with encryption & versioning
│   ├── dynamodb/                   # DynamoDB table (cattleId + timestamp)
│   ├── sqs/                        # SQS queue for telemetry messages
│   ├── lambda/                     # cattle-telemetry processor Lambda
│   ├── lambda-query/               # cattle-query REST Lambda
│   ├── api-gateway/                # HTTP API Gateway (v2)
│   ├── cloudwatch/                 # Alarms + dashboard
│   └── monitoring/                 # Prometheus + Grafana + Alertmanager
│
├── k8s-manifests/
│   ├── namespace.yaml              # farmlytics namespace
│   ├── api-deployment.yaml         # farmlytics-api Deployment
│   ├── api-service.yaml            # farmlytics-api Service
│   ├── api-configmap.yaml          # API configuration
│   ├── mqtt-deployment.yaml        # mqtt-broker Deployment
│   ├── mqtt-service.yaml           # mqtt-broker Service
│   └── monitoring/
│       ├── namespace.yaml          # monitoring namespace (reference)
│       ├── servicemonitor-farmlytics.yaml # ServiceMonitor (reference)
│       └── pod-alerts.yaml         # PrometheusRule (reference)
│
├── lambda/
│   ├── cattle_telemetry/
│   │   └── index.py               # SQS consumer → DynamoDB writer
│   └── cattle_query/
│       └── index.py               # DynamoDB reader → API response
│
└── scripts/
    └── bulk_load_cattle.py         # 20K record CSV → DynamoDB bulk loader
```

---

## 5. Terraform Modules

### Module Dependency Graph

```
vpc
 └── subnets
      ├── gateways
      │    └── routing
      ├── bastion (optional)
      ├── eks-cluster
      │    └── eks-node-group
      │         └── monitoring ← (Prometheus + Grafana + Alertmanager)
      └── ecr

dynamodb ─────────┐
sqs               ├──→ lambda (cattle-telemetry)
s3 (artifacts)    │
                  └──→ lambda-query (cattle-query)
                            └──→ api-gateway
                                      └──→ cloudwatch
```

### Module: `vpc`
- Creates a dedicated VPC (`10.99.0.0/16`)
- Enables DNS hostnames and resolution for EKS
- Dual-stack IPv4 + IPv6 support

### Module: `subnets`
- **2 Public subnets** (`10.99.0.0/24`, `10.99.1.0/24`) — Load balancers, NAT GW
- **2 Private App subnets** (`10.99.2.0/24`, `10.99.3.0/24`) — EKS nodes
- **2 Private DB subnets** (`10.99.4.0/24`, `10.99.5.0/24`) — Reserved for databases
- EKS-required tags applied automatically

### Module: `gateways`
- Internet Gateway for public internet access
- NAT Gateway + Elastic IP for private subnet egress

### Module: `routing`
- Public route table → Internet Gateway
- Private app route table → NAT Gateway
- Private DB route table → local only

### Module: `bastion`
- Optional EC2 bastion host (`t4g.micro`) in public subnet
- SSH access restricted by CIDR block
- **Currently disabled** due to EIP limit — re-enable by setting `enable_bastion_host = true` after releasing unused EIPs

### Module: `ecr`
- Private ECR repository per cluster
- Used for `farmlytics-api` and `mqtt-broker` container images

### Module: `eks-cluster`
- EKS control plane (`v1.33`)
- Both public **and** private endpoint access enabled
- Cluster IAM role with required policies

### Module: `eks-node-group`
- Managed node group using `t4g.medium` (ARM64 Graviton)
- 1–3 nodes, desired 2, 30 GB disk
- Placed in private app subnets

### Module: `s3`
- Private S3 bucket with:
  - Server-side encryption (AES-256)
  - Public access block enabled
  - Versioning enabled

### Module: `dynamodb`
- Table: `FarmlyticsCattleTelemetry`
- **Partition key**: `cattleId` (String)
- **Sort key**: `timestamp` (String)
- Billing: `PAY_PER_REQUEST` (on-demand)

### Module: `sqs`
- Queue: `farmlytics-eks-cluster-cattle-telemetry`
- Event source for the telemetry Lambda

### Module: `lambda`
- Function: `farmlytics-eks-cluster-cattle-telemetry`
- Triggered by SQS queue
- Writes records to DynamoDB
- Runtime: Python 3.x, 128MB, 30s timeout
- IAM: DynamoDB PutItem, SQS ReceiveMessage/DeleteMessage

### Module: `lambda-query`
- Function: `farmlytics-eks-cluster-cattle-query`
- Responds to API Gateway HTTP GET requests
- Queries DynamoDB by `cattleId`, returns latest record
- IAM: DynamoDB Query

### Module: `api-gateway`
- HTTP API v2 (`$default` stage, auto-deployed)
- Route: `GET /cattle?cattleId={id}` → lambda-query
- CORS enabled

### Module: `cloudwatch`
- **Alarms:**
  - `processor-lambda-errors` — telemetry Lambda error rate
  - `processor-lambda-throttles` — telemetry Lambda throttles
  - `query-lambda-errors` — query Lambda error rate
  - `query-lambda-throttles` — query Lambda throttles
- **Dashboard:** Lambda execution, error rates, duration

### Module: `monitoring`
- Full Prometheus + Grafana + Alertmanager via `kube-prometheus-stack` Helm chart
- See [Section 10](#10-monitoring-stack) for full details

---

## 6. Networking Layer

### VPC Layout

```
VPC: 10.99.0.0/16 (ap-south-1)
│
├── Public Subnets (internet-facing)
│   ├── 10.99.0.0/24  (ap-south-1a)  ← NAT GW, Load Balancers
│   └── 10.99.1.0/24  (ap-south-1b)  ← NAT GW, Load Balancers
│
├── Private App Subnets (EKS nodes)
│   ├── 10.99.2.0/24  (ap-south-1a)  ← EKS workers, pods
│   └── 10.99.3.0/24  (ap-south-1b)  ← EKS workers, pods
│
└── Private DB Subnets (reserved)
    ├── 10.99.4.0/24  (ap-south-1a)
    └── 10.99.5.0/24  (ap-south-1b)
```

### Security
- EKS nodes run in private subnets — no direct internet exposure
- Pods access internet via NAT Gateway (egress only)
- Grafana is exposed via an AWS LoadBalancer (ELB) on a public IP
- IPv6 is dual-stack enabled throughout

---

## 7. EKS Cluster

### Cluster Details

| Property | Value |
|---|---|
| Cluster Name | `farmlytics-eks-cluster` |
| Kubernetes Version | `1.33` |
| Region | `ap-south-1` |
| Node Type | `t4g.medium` (ARM64, 2 vCPU, 4 GB RAM) |
| Node Count | Min: 1 / Desired: 2 / Max: 3 |
| Disk | 30 GB per node |
| Capacity Type | ON_DEMAND |
| API Endpoint | Public + Private |

### IAM Roles for Service Accounts (IRSA)

IRSA is configured via an OpenID Connect (OIDC) provider registered for the cluster:

1. **OIDC Provider** — Created from the cluster's OIDC issuer URL + TLS certificate thumbprint
2. **Prometheus IAM Role** — Assumes the role via web identity (tied to the `kube-prometheus-stack-prometheus` service account in the `monitoring` namespace)
3. **Policy** — `CloudWatchReadOnlyAccess` attached to the Prometheus role

This follows the principle of least privilege — Prometheus only gets the access it needs, without static credentials.

---

## 8. Application Layer

### `farmlytics-api`

| Property | Value |
|---|---|
| Deployment | `k8s-manifests/api-deployment.yaml` |
| Port | 8080 (HTTP) |
| Namespace | `farmlytics` |
| ConfigMap | API environment variables |
| Service | ClusterIP (internal) on port 80 |

### `mqtt-broker`

| Property | Value |
|---|---|
| Deployment | `k8s-manifests/mqtt-deployment.yaml` |
| Port | 1883 (MQTT), 9090 (metrics) |
| Namespace | `farmlytics` |
| Service | ClusterIP |

Both pods are labelled with `app.kubernetes.io/part-of: farmlytics` so the Prometheus ServiceMonitor can auto-discover them.

---

## 9. Data Pipeline

### Ingestion Flow

```
IoT Device / Simulator
       │
       ▼ MQTT publish
mqtt-broker (EKS pod)
       │
       ▼ enqueue
SQS: farmlytics-eks-cluster-cattle-telemetry
       │
       ▼ trigger (batch, SQS event source mapping)
Lambda: cattle-telemetry
       │
       ▼ PutItem
DynamoDB: FarmlyticsCattleTelemetry
```

### Query Flow

```
Client HTTP GET /cattle?cattleId=CATTLE_1234
       │
       ▼
API Gateway HTTP API
       │
       ▼ invoke
Lambda: cattle-query
       │
       ▼ Query (cattleId GSI, ScanIndexForward=False, Limit=1)
DynamoDB: FarmlyticsCattleTelemetry
       │
       ▼ JSON response
Client
```

### DynamoDB Schema

| Attribute | Type | Key |
|---|---|---|
| `cattleId` | String | Partition Key |
| `timestamp` | String | Sort Key |
| `location` | String | — |
| `age` | Number (Decimal) | — |
| `temperature` | Number (Decimal) | — |
| `heartbeat` | Number (Decimal) | — |
| `status` | String | — (computed) |

**Status logic:** `"Healthy"` if `temperature < 39.5`, else `"At Risk"`

### Bulk Data Loading

A Python script `scripts/bulk_load_cattle.py` loaded the 20,000-record `cattle_farmlytics_dataset.csv` into DynamoDB:
- Used `boto3` `batch_writer()` for efficient batching (25 items/call)
- Loaded 20,000 records in **23.2 seconds** at **863 records/sec**
- Zero failures

---

## 10. Monitoring Stack

### Components

| Component | Role | Access |
|---|---|---|
| **Prometheus** | Metrics scraping & storage | Internal (`ClusterIP`) |
| **Grafana** | Dashboards & visualization | External (`LoadBalancer`) |
| **Alertmanager** | Alert routing & deduplication | Internal |
| **Node Exporter** | Node-level metrics (CPU, mem, disk) | DaemonSet |
| **kube-state-metrics** | Kubernetes object state metrics | Deployment |

### Grafana Access

```
URL:      http://<EXTERNAL-IP>   (get from: kubectl get svc -n monitoring | grep grafana)
Username: admin
Password: FarmlyticsAdmin123!
```

> **Security Note:** Change the default password in production. Store it in AWS Secrets Manager.

### Prometheus Configuration

| Setting | Value |
|---|---|
| Retention | `10d` |
| Storage | 10Gi PVC (`ReadWriteOnce`) |
| CPU Request/Limit | `200m` / `500m` |
| Memory Request/Limit | `512Mi` / `1Gi` |
| Namespace scraping | All namespaces (selector nil values = false) |

### Custom Pod Alert Rules

All 7 rules are deployed via `additionalPrometheusRulesMap` inside the Helm release:

| Alert Name | Severity | Trigger Condition | For |
|---|---|---|---|
| `PodCrashLoopBackOff` | 🔴 critical | `kube_pod_container_status_waiting_reason{reason="CrashLoopBackOff"} >= 1` | 5m |
| `PodOOMKilled` | 🟡 warning | `kube_pod_container_status_last_terminated_reason{reason="OOMKilled"} == 1` | 0m (instant) |
| `PodNotReady` | 🟡 warning | Pod in `Pending\|Unknown` phase | 5m |
| `DeploymentReplicasMismatch` | 🟡 warning | Spec replicas ≠ available replicas | 10m |
| `HighPodRestartCount` | 🟡 warning | >5 restarts in last 1 hour | 5m |
| `ContainerHighCPUUsage` | 🟡 warning | CPU usage >80% of limit | 10m |
| `ContainerHighMemoryUsage` | 🟡 warning | Memory usage >85% of limit | 10m |

### ServiceMonitor for Farmlytics Apps

Prometheus auto-discovers `farmlytics-api` and `mqtt-broker` pods via the `additionalServiceMonitors` configuration:

```yaml
selector:
  matchLabels:
    app.kubernetes.io/part-of: farmlytics
namespaceSelector:
  matchNames: [farmlytics]
endpoints:
  - port: http
    path: /metrics
    interval: 30s
```

### Default Kubernetes Alerts Enabled

- `alertmanager`, `general`, `kubernetesApps`
- `kubernetesResources`, `kubernetesSystem`
- `node`, `prometheus`

---

## 11. Kubernetes Manifests

### `namespace.yaml`
Creates the `farmlytics` namespace for application workloads.

### `api-deployment.yaml`
- Deploys `farmlytics-api` container from ECR
- Environment variables sourced from ConfigMap
- Requests: 100m CPU / 128Mi memory
- Limits: 500m CPU / 512Mi memory

### `api-service.yaml`
- ClusterIP service on port 80 → container port 8080

### `api-configmap.yaml`
- API configuration key-value pairs (e.g., DYNAMODB_TABLE, AWS_REGION)

### `mqtt-deployment.yaml`
- Deploys `mqtt-broker` container
- Exposes MQTT port 1883 and metrics port 9090

### `mqtt-service.yaml`
- ClusterIP service exposing both ports

---

## 12. Configuration Reference

### `terraform.tfvars` — Full Reference

```hcl
# Region
aws_region = "ap-south-1"

# VPC
vpc_cidr = "10.99.0.0/16"
vpc_name = "farmlytics-eks-vpc"

# IPv6
enable_ipv6                     = true
assign_ipv6_cidr_block          = true
assign_ipv6_address_on_creation = true

# Subnets
public_subnet_count      = 2
private_app_subnet_count = 2
private_db_subnet_count  = 2

# EKS Cluster
eks_cluster_name        = "farmlytics-eks-cluster"
eks_cluster_version     = "1.33"
eks_endpoint_private_access = true
eks_endpoint_public_access  = true

# EKS Node Group
eks_node_instance_types = ["t4g.medium"]
eks_node_min_size       = 1
eks_node_desired_size   = 2
eks_node_max_size       = 3
eks_node_disk_size      = 30
eks_node_capacity_type  = "ON_DEMAND"

# Bastion (disabled — AWS EIP limit reached)
enable_bastion_host   = false

# Feature Flags
enable_s3         = true
enable_dynamodb   = true
enable_sqs        = true
enable_lambda     = true
enable_lambda_query = true
enable_api_gateway = true
enable_cloudwatch = true
enable_monitoring  = true

# DynamoDB
dynamodb_table_name = "FarmlyticsCattleTelemetry"

# Lambda
lambda_timeout    = 30
lambda_memory_size = 128

# Monitoring
grafana_admin_password = "FarmlyticsAdmin123!"  # Change in production!
grafana_service_type   = "LoadBalancer"
prometheus_retention   = "10d"
enable_alertmanager    = true
```

---

## 13. Deployment Guide

### Prerequisites

- Terraform >= 1.0
- AWS CLI configured (`aws configure`)
- `kubectl` installed
- `helm` >= 3.0
- Python 3.x + `boto3` (for bulk loading)

### Step 1 — Initialize

```bash
cd farmlytics-eks-infra
terraform init
```

### Step 2 — Validate

```bash
terraform validate
```

### Step 3 — Plan

```bash
terraform plan
```

> Review the plan — expect ~50 resources to be created.

### Step 4 — Apply

```bash
terraform apply
```

EKS cluster takes ~15 minutes. Monitoring stack deployment takes ~2 minutes after EKS is ready.

### Step 5 — Configure kubectl

```bash
aws eks update-kubeconfig \
  --name farmlytics-eks-cluster \
  --region ap-south-1
```

### Step 6 — Deploy Application Pods

```bash
kubectl apply -f k8s-manifests/namespace.yaml
kubectl apply -f k8s-manifests/api-configmap.yaml
kubectl apply -f k8s-manifests/api-deployment.yaml
kubectl apply -f k8s-manifests/api-service.yaml
kubectl apply -f k8s-manifests/mqtt-deployment.yaml
kubectl apply -f k8s-manifests/mqtt-service.yaml
```

### Step 7 — Load Test Data

```bash
python scripts/bulk_load_cattle.py
```

### Step 8 — Verify Monitoring

```bash
# Check all monitoring pods are Running
kubectl get pods -n monitoring

# Get Grafana's external URL
kubectl get svc -n monitoring | grep grafana

# Verify Prometheus scrape targets
kubectl port-forward svc/kube-prometheus-stack-prometheus -n monitoring 9090:9090
# Visit http://localhost:9090/targets
```

### Destroy (Tear Down)

```bash
terraform destroy
```

> ⚠️ This deletes **all** resources including DynamoDB data. Takes ~15 minutes.

---

## 14. Operations Guide

### Scaling Nodes

```bash
# Update terraform.tfvars
eks_node_desired_size = 3
eks_node_max_size     = 5

terraform apply
```

### Accessing Grafana

1. Get the LoadBalancer IP: `kubectl get svc -n monitoring | grep grafana`
2. Open: `http://<EXTERNAL-IP>`
3. Login: `admin` / `FarmlyticsAdmin123!`
4. Pre-built dashboards available for:
   - Kubernetes cluster overview
   - Node metrics (CPU, memory, disk, network)
   - Pod metrics per namespace

### Testing the API

```bash
# Get the API URL from Terraform output
terraform output api_gateway_url

# Query a cattle record
curl "https://<API-URL>/cattle?cattleId=CATTLE_8394"
```

### Checking Pod Alerts

```bash
# View all PrometheusRule objects
kubectl get prometheusrules -n monitoring

# View current alerts in Alertmanager
kubectl port-forward svc/kube-prometheus-stack-alertmanager -n monitoring 9093:9093
# Visit http://localhost:9093
```

### Re-enabling the Bastion Host

First release unused EIPs in AWS:
```bash
# Find unassociated EIPs
aws ec2 describe-addresses \
  --query "Addresses[?AssociationId==null].AllocationId" \
  --region ap-south-1 \
  --output text

# Release each one
aws ec2 release-address --allocation-id <eipalloc-xxx> --region ap-south-1
```

Then re-enable in `terraform.tfvars`:
```hcl
enable_bastion_host = true
```

And apply:
```bash
terraform apply
```

### Updating the Monitoring Chart Version

In `modules/monitoring/variables.tf`, update:
```hcl
variable "chart_version" {
  default = "67.4.0"  # Update this version
}
```

Then run `terraform apply`.
