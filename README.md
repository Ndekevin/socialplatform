# VProfile GitOps Project

A production-ready Java Spring Boot application deployed on AWS EKS using GitOps principles with comprehensive automation.

## 📋 Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Detailed Setup](#detailed-setup)
- [Configuration](#configuration)
- [Deployment](#deployment)
- [Monitoring](#monitoring)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)

## 🎯 Overview

VProfile is a full-stack web application featuring:

- **Backend**: Java Spring Boot with Spring MVC, Spring Security, Spring Data JPA
- **Frontend**: JSP views with Bootstrap
- **Database**: MySQL 8
- **Cache**: Memcached
- **Message Queue**: RabbitMQ
- **Search**: Elasticsearch (optional)
- **Infrastructure**: AWS EKS (Kubernetes)
- **IaC**: Terraform
- **CI/CD**: Jenkins / GitHub Actions
- **GitOps**: ArgoCD (Phase 2)

### Key Features

✅ **Automated Infrastructure**: One-command setup with Terraform  
✅ **Containerized Services**: Docker multi-stage builds  
✅ **Kubernetes Native**: Scalable deployments with health checks  
✅ **GitOps Ready**: Infrastructure and app configs in Git  
✅ **Security**: AWS Secrets Manager integration  
✅ **Monitoring**: Prometheus & Grafana ready  
✅ **High Availability**: Multi-AZ deployment support  

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                         Internet                             │
└────────────────────────┬────────────────────────────────────┘
                         │
                    ┌────▼────┐
                    │   ALB   │ (AWS Load Balancer)
                    └────┬────┘
                         │
┌────────────────────────┼────────────────────────────────────┐
│                   AWS EKS Cluster                            │
│                        │                                     │
│  ┌─────────────────────▼─────────────────────┐              │
│  │      Nginx Ingress Controller             │              │
│  └─────────────────────┬─────────────────────┘              │
│                        │                                     │
│  ┌─────────────────────▼─────────────────────┐              │
│  │     VProfile Application (Java)           │              │
│  │  ┌────────────┐  ┌────────────┐           │              │
│  │  │   Pod 1    │  │   Pod 2    │           │              │
│  │  └────────────┘  └────────────┘           │              │
│  └────┬──────────┬──────────┬────────────────┘              │
│       │          │          │                                │
│  ┌────▼────┐ ┌──▼──────┐ ┌─▼────────┐                      │
│  │  MySQL  │ │Memcached│ │ RabbitMQ │                       │
│  │   Pod   │ │   Pod   │ │   Pod    │                       │
│  └─────────┘ └─────────┘ └──────────┘                       │
└──────────────────────────────────────────────────────────────┘

External Services (Optional):
- Amazon RDS (MySQL)
- Amazon ElastiCache (Memcached)
- Amazon MQ (RabbitMQ)
```

### Technology Stack

| Component | Technology | Version |
|-----------|-----------|---------|
| Application | Java Spring Boot | JDK 11 |
| Build Tool | Maven | 3.x |
| Web Server | Apache Tomcat | 9.x |
| Database | MySQL | 8.0 |
| Cache | Memcached | Latest |
| Message Queue | RabbitMQ | Latest |
| Container Runtime | Docker | 20.x+ |
| Orchestration | Kubernetes | 1.28+ |
| Cloud Platform | AWS EKS | 1.28+ |
| Infrastructure as Code | Terraform | 1.6.3+ |
| CI/CD | Jenkins / GitHub Actions | - |
| Ingress | Nginx Ingress Controller | Latest |
| Secrets | AWS Secrets Manager | - |

## 📦 Prerequisites

### Required Tools

Install the following tools before starting:

1. **AWS CLI** (v2.x+)
   ```bash
   # macOS
   brew install awscli
   
   # Linux
   curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
   unzip awscliv2.zip
   sudo ./aws/install
   
   # Verify
   aws --version
   ```

2. **Terraform** (v1.6.3+)
   ```bash
   # macOS
   brew tap hashicorp/tap
   brew install hashicorp/tap/terraform
   
   # Linux
   wget https://releases.hashicorp.com/terraform/1.6.3/terraform_1.6.3_linux_amd64.zip
   unzip terraform_1.6.3_linux_amd64.zip
   sudo mv terraform /usr/local/bin/
   
   # Verify
   terraform --version
   ```

3. **kubectl** (v1.28+)
   ```bash
   # macOS
   brew install kubectl
   
   # Linux
   curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
   sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
   
   # Verify
   kubectl version --client
   ```

4. **Helm** (v3.12+)
   ```bash
   # macOS
   brew install helm
   
   # Linux
   curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
   
   # Verify
   helm version
   ```

5. **Git**
   ```bash
   # macOS
   brew install git
   
   # Linux
   sudo apt-get install git  # Ubuntu/Debian
   sudo yum install git      # CentOS/RHEL
   
   # Verify
   git --version
   ```

### AWS Account Setup

1. **Create AWS Account** (if you don't have one)
   - Go to https://aws.amazon.com/
   - Click "Create an AWS Account"
   - Follow the registration process

2. **Configure AWS CLI**
   ```bash
   aws configure
   ```
   Enter:
   - AWS Access Key ID
   - AWS Secret Access Key
   - Default region (e.g., `us-east-1`)
   - Default output format: `json`

3. **Verify AWS Access**
   ```bash
   aws sts get-caller-identity
   ```

### Required AWS Permissions

Your IAM user/role needs the following permissions:
- EC2 (VPC, Security Groups, etc.)
- EKS (Cluster management)
- IAM (Role creation)
- S3 (State storage)
- DynamoDB (State locking)
- Secrets Manager (Secret storage)
- CloudWatch (Logging)

**Recommended**: Use an IAM role with `AdministratorAccess` for initial setup, then create least-privilege roles for production.

## 🚀 Quick Start

### Option 1: Automated Setup (Recommended)

```bash
# Clone the repository
git clone https://github.com/YOUR_USERNAME/vprofile-gitops.git
cd vprofile-gitops

# Make setup script executable
chmod +x setup.sh

# Run automated setup
./setup.sh

# Follow the prompts
```

The automated script will:
1. ✅ Check prerequisites
2. ✅ Create S3 backend for Terraform state
3. ✅ Deploy AWS infrastructure (VPC, EKS)
4. ✅ Configure kubectl
5. ✅ Install Nginx Ingress Controller
6. ✅ Install cert-manager for TLS
7. ✅ Create secrets in AWS Secrets Manager
8. ✅ Deploy application to Kubernetes
9. ✅ Initialize database

**Estimated time**: 15-20 minutes

### Option 2: Manual Setup

See [Detailed Setup](#detailed-setup) section below.

## 📖 Detailed Setup

### Step 1: Clone Repository

```bash
git clone https://github.com/YOUR_USERNAME/vprofile-gitops.git
cd vprofile-gitops
```

### Step 2: Configure Terraform Variables

Create `terraform/terraform.tfvars`:

```hcl
region      = "us-east-1"
clusterName = "vprofile-eks-dev"
environment = "dev"

# Optional: Customize instance types
node_instance_types = ["t3.medium"]
node_desired_size   = 2
node_min_size       = 1
node_max_size       = 4
```

### Step 3: Initialize Terraform

```bash
cd terraform

# Create S3 bucket for state (one-time)
aws s3api create-bucket \
  --bucket vprofile-terraform-state-dev \
  --region us-east-1

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket vprofile-terraform-state-dev \
  --versioning-configuration Status=Enabled

# Initialize Terraform
terraform init

# Review the plan
terraform plan

# Apply infrastructure
terraform apply
```

### Step 4: Configure kubectl

```bash
# Update kubeconfig
aws eks update-kubeconfig \
  --region us-east-1 \
  --name vprofile-eks-dev

# Verify connection
kubectl get nodes
```

### Step 5: Install Nginx Ingress Controller

```bash
# Add Helm repository
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

# Install
helm install ingress-nginx ingress-nginx/ingress-nginx \
  --create-namespace \
  --namespace ingress-nginx \
  --set controller.service.type=LoadBalancer

# Wait for Load Balancer
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=300s

# Get Load Balancer URL
kubectl get svc -n ingress-nginx
```

### Step 6: Create Kubernetes Secrets

```bash
# Create namespace
kubectl create namespace vprofile-dev

# Create database secret
kubectl create secret generic app-secret \
  --from-literal=db-pass=YOUR_DB_PASSWORD \
  --from-literal=rmq-pass=YOUR_RMQ_PASSWORD \
  -n vprofile-dev
```

### Step 7: Deploy Application

```bash
# Apply Kubernetes manifests
kubectl apply -f kubernetes/ -n vprofile-dev

# Watch deployment
kubectl get pods -n vprofile-dev -w
```

### Step 8: Initialize Database

```bash
# Wait for database pod
kubectl wait --for=condition=ready pod \
  --selector=app=vprodb \
  --timeout=300s \
  -n vprofile-dev

# Get pod name
DB_POD=$(kubectl get pod -n vprofile-dev -l app=vprodb -o jsonpath='{.items[0].metadata.name}')

# Copy and execute SQL
kubectl cp src/main/resources/db_backup.sql vprofile-dev/${DB_POD}:/tmp/
kubectl exec -n vprofile-dev ${DB_POD} -- \
  mysql -u root -pYOUR_DB_PASSWORD accounts < /tmp/db_backup.sql
```

### Step 9: Access Application

```bash
# Get Ingress URL
kubectl get ingress -n vprofile-dev

# Port-forward for local testing
kubectl port-forward svc/my-app 8080:8080 -n vprofile-dev

# Access at http://localhost:8080
```

## ⚙️ Configuration

### Environment Variables

The application uses the following configuration (from `application.properties`):

| Variable | Default | Description |
|----------|---------|-------------|
| `jdbc.url` | `jdbc:mysql://vprodb:3306/accounts` | Database connection |
| `jdbc.username` | `root` | Database user |
| `jdbc.password` | From secret | Database password |
| `memcached.active.host` | `vprocache01` | Memcached hostname |
| `memcached.active.port` | `11211` | Memcached port |
| `rabbitmq.address` | `vpromq01` | RabbitMQ hostname |
| `rabbitmq.port` | `15672` | RabbitMQ port |
| `rabbitmq.username` | `guest` | RabbitMQ user |
| `rabbitmq.password` | From secret | RabbitMQ password |

### Kubernetes Resources

**Resource Limits** (Recommended):

```yaml
resources:
  limits:
    cpu: "1"
    memory: "1Gi"
  requests:
    cpu: "500m"
    memory: "512Mi"
```

**Replicas**:
- Development: 1-2 replicas
- Staging: 2-3 replicas
- Production: 3-5 replicas with HPA

## 🚢 Deployment

### CI/CD with Jenkins

The Jenkinsfile includes:
1. Build (Maven)
2. Unit Tests
3. Integration Tests
4. Code Analysis (Checkstyle)
5. SonarQube Quality Gate
6. Publish to Nexus

### GitOps with ArgoCD (Coming Soon)

```bash
# Install ArgoCD
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Access ArgoCD UI
kubectl port-forward svc/argocd-server -n argocd 8080:443
```

### Manual Deployment

```bash
# Build Docker image
docker build -t vprofile/vprofileapp:v1.0.0 .

# Push to registry
docker push vprofile/vprofileapp:v1.0.0

# Update image in deployment
kubectl set image deployment/vproapp vproapp=vprofile/vprofileapp:v1.0.0 -n vprofile-dev

# Rollout status
kubectl rollout status deployment/vproapp -n vprofile-dev
```

## 📊 Monitoring

### View Logs

```bash
# Application logs
kubectl logs -f deployment/vproapp -n vprofile-dev

# Database logs
kubectl logs -f deployment/vprodb -n vprofile-dev

# All pods
kubectl logs -f -l app=vproapp -n vprofile-dev
```

### Metrics

```bash
# Resource usage
kubectl top pods -n vprofile-dev
kubectl top nodes

# Describe pod
kubectl describe pod POD_NAME -n vprofile-dev
```

### Health Checks

```bash
# Check pod status
kubectl get pods -n vprofile-dev

# Check services
kubectl get svc -n vprofile-dev

# Check ingress
kubectl get ingress -n vprofile-dev
```

## 🔧 Troubleshooting

### Common Issues

#### 1. Pods Not Starting

```bash
# Check events
kubectl get events -n vprofile-dev --sort-by='.lastTimestamp'

# Check pod details
kubectl describe pod POD_NAME -n vprofile-dev

# Check logs
kubectl logs POD_NAME -n vprofile-dev
```

#### 2. Database Connection Issues

```bash
# Test database connectivity
kubectl exec -it VPROAPP_POD -n vprofile-dev -- nc -zv vprodb 3306

# Check database pod
kubectl logs -f deployment/vprodb -n vprofile-dev

# Verify secret
kubectl get secret app-secret -n vprofile-dev -o yaml
```

#### 3. Ingress Not Working

```bash
# Check ingress controller
kubectl get pods -n ingress-nginx

# Check ingress resource
kubectl describe ingress vpro-ingress -n vprofile-dev

# Get LoadBalancer URL
kubectl get svc -n ingress-nginx ingress-nginx-controller
```

#### 4. Image Pull Errors

```bash
# Check image name
kubectl describe pod POD_NAME -n vprofile-dev | grep Image

# Create image pull secret (if using private registry)
kubectl create secret docker-registry regcred \
  --docker-server=DOCKER_REGISTRY \
  --docker-username=USERNAME \
  --docker-password=PASSWORD \
  -n vprofile-dev
```

### Debug Commands

```bash
# Interactive shell in pod
kubectl exec -it POD_NAME -n vprofile-dev -- /bin/bash

# Copy files from pod
kubectl cp vprofile-dev/POD_NAME:/path/to/file ./local-file

# Port forward for debugging
kubectl port-forward pod/POD_NAME 8080:8080 -n vprofile-dev

# Get cluster info
kubectl cluster-info

# Get API resources
kubectl api-resources
```

## 🧹 Cleanup

### Delete Application

```bash
kubectl delete namespace vprofile-dev
```

### Destroy Infrastructure

```bash
cd terraform
terraform destroy
```

### Delete S3 State Bucket

```bash
# Empty bucket first
aws s3 rm s3://vprofile-terraform-state-dev --recursive

# Delete bucket
aws s3api delete-bucket \
  --bucket vprofile-terraform-state-dev \
  --region us-east-1
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License.

## 📞 Support

For issues and questions:
- Create an issue on GitHub
- Email: support@vprofile.com
- Documentation: https://docs.vprofile.com

## 🙏 Acknowledgments

- Spring Framework team
- Kubernetes community
- Terraform AWS modules
- DevOps best practices from AWS Well-Architected Framework

---

**Made with ❤️ by the VProfile Team**
