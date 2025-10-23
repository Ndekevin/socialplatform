# VProfile GitOps - Quick Start Guide

Get your application running on AWS EKS in under 20 minutes!

## 🚀 Prerequisites (5 minutes)

Install these tools first:

```bash
# macOS
brew install awscli terraform kubectl helm

# Linux (Ubuntu/Debian)
sudo apt-get update
sudo apt-get install -y awscli
# Follow official docs for Terraform, kubectl, helm

# Configure AWS
aws configure
# Enter: Access Key, Secret Key, Region (us-east-1), Format (json)
```

## ⚡ Automated Setup (15 minutes)

### 1. Clone and Prepare

```bash
git clone https://github.com/YOUR_USERNAME/vprofile-gitops.git
cd vprofile-gitops
chmod +x setup.sh cleanup.sh
```

### 2. Run Setup Script

```bash
./setup.sh --environment dev --region us-east-1
```

That's it! The script will automatically:
- ✅ Create AWS infrastructure (VPC, EKS)
- ✅ Configure kubectl
- ✅ Install ingress controller
- ✅ Deploy application
- ✅ Initialize database

### 3. Get Application URL

```bash
# The script will output the URL, or get it manually:
kubectl get ingress -n vprofile-dev

# For local testing:
kubectl port-forward svc/my-app 8080:8080 -n vprofile-dev
# Open http://localhost:8080
```

## 🎯 Manual Setup (If Automated Fails)

### Step 1: Create Infrastructure (10 min)

```bash
cd terraform

# Create S3 bucket for state
aws s3api create-bucket \
  --bucket vprofile-terraform-state-dev \
  --region us-east-1

# Initialize and apply
terraform init
terraform plan
terraform apply
```

### Step 2: Configure kubectl (1 min)

```bash
aws eks update-kubeconfig \
  --region us-east-1 \
  --name vprofile-eks-dev

kubectl get nodes
```

### Step 3: Install Ingress (2 min)

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

helm install ingress-nginx ingress-nginx/ingress-nginx \
  --create-namespace \
  --namespace ingress-nginx \
  --set controller.service.type=LoadBalancer
```

### Step 4: Deploy Application (2 min)

```bash
kubectl create namespace vprofile-dev
kubectl apply -f kubernetes/ -n vprofile-dev
kubectl get pods -n vprofile-dev -w
```

## 🔍 Verify Deployment

```bash
# Check all pods are running
kubectl get pods -n vprofile-dev

# Expected output:
# NAME                      READY   STATUS    RESTARTS
# vproapp-xxxxx             1/1     Running   0
# vprodb-xxxxx              1/1     Running   0
# vpromc-xxxxx              1/1     Running   0
# vpromq01-xxxxx            1/1     Running   0

# Get ingress URL
kubectl get ingress -n vprofile-dev

# Test application
curl http://YOUR-INGRESS-URL
```

## 🧹 Cleanup

When done testing:

```bash
./cleanup.sh --environment dev --yes
```

## ⚠️ Troubleshooting

### Pods not starting?

```bash
kubectl describe pod POD_NAME -n vprofile-dev
kubectl logs POD_NAME -n vprofile-dev
```

### Can't access application?

```bash
# Check ingress
kubectl get ingress -n vprofile-dev
kubectl describe ingress vpro-ingress -n vprofile-dev

# Port-forward instead
kubectl port-forward svc/my-app 8080:8080 -n vprofile-dev
```

### Database connection failed?

```bash
# Check database pod
kubectl get pod -l app=vprodb -n vprofile-dev
kubectl logs -f deployment/vprodb -n vprofile-dev

# Reinitialize database
kubectl exec -it VPRODB_POD -n vprofile-dev -- mysql -u root -pvprodbpass accounts
```

## 💰 Cost Estimate

**Development Setup:**
- EKS Cluster: ~$73/month
- EC2 Nodes (2x t3.small): ~$30/month
- NAT Gateway: ~$32/month
- Load Balancer: ~$20/month
- **Total: ~$155/month**

**To Reduce Costs:**
- Use t3.micro nodes
- Single NAT Gateway (already configured)
- Stop cluster when not in use

## 📚 Next Steps

1. ✅ **Configure DNS**: Point your domain to the Load Balancer
2. ✅ **Setup SSL**: Configure cert-manager for HTTPS
3. ✅ **CI/CD**: Connect Jenkins or GitHub Actions
4. ✅ **Monitoring**: Install Prometheus & Grafana
5. ✅ **Production**: Use managed services (RDS, ElastiCache)

## 🆘 Get Help

- 📖 Full documentation: See README.md
- 🐛 Issues: Create GitHub issue
- 💬 Questions: support@vprofile.com

## ⭐ Quick Commands Cheat Sheet

```bash
# View pods
kubectl get pods -n vprofile-dev

# View logs
kubectl logs -f deployment/vproapp -n vprofile-dev

# Restart deployment
kubectl rollout restart deployment/vproapp -n vprofile-dev

# Scale application
kubectl scale deployment/vproapp --replicas=3 -n vprofile-dev

# Get service URL
kubectl get svc -n vprofile-dev

# Port forward
kubectl port-forward svc/my-app 8080:8080 -n vprofile-dev

# Delete everything
./cleanup.sh --environment dev --yes
```

---

**Need more details?** Check the comprehensive README.md and PROJECT_ANALYSIS.md files!
