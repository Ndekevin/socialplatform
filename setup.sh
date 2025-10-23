#!/bin/bash

################################################################################
# VProfile GitOps - Automated Setup Script
################################################################################
# This script automates the complete setup of the VProfile application on AWS EKS
# 
# Prerequisites:
# - AWS CLI configured with appropriate credentials
# - Terraform >= 1.6.3
# - kubectl >= 1.28
# - helm >= 3.12
# - git
#
# Usage:
#   ./setup.sh [OPTIONS]
#
# Options:
#   --skip-terraform    Skip Terraform infrastructure creation
#   --skip-k8s          Skip Kubernetes deployment
#   --environment       Environment name (dev/staging/prod) [default: dev]
#   --region            AWS region [default: us-east-1]
#   --help              Show this help message
#
################################################################################

set -e  # Exit on error
set -o pipefail  # Exit on pipe failure

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default configuration
ENVIRONMENT="${ENVIRONMENT:-dev}"
AWS_REGION="${AWS_REGION:-us-east-1}"
SKIP_TERRAFORM=false
SKIP_K8S=false
CLUSTER_NAME="vprofile-eks-${ENVIRONMENT}"
S3_BUCKET="vprofile-terraform-state-${ENVIRONMENT}"

################################################################################
# Helper Functions
################################################################################

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_prerequisites() {
    log_info "Checking prerequisites..."
    
    local missing_tools=()
    
    if ! command -v aws &> /dev/null; then
        missing_tools+=("aws-cli")
    fi
    
    if ! command -v terraform &> /dev/null; then
        missing_tools+=("terraform")
    fi
    
    if ! command -v kubectl &> /dev/null; then
        missing_tools+=("kubectl")
    fi
    
    if ! command -v helm &> /dev/null; then
        missing_tools+=("helm")
    fi
    
    if ! command -v git &> /dev/null; then
        missing_tools+=("git")
    fi
    
    if [ ${#missing_tools[@]} -ne 0 ]; then
        log_error "Missing required tools: ${missing_tools[*]}"
        log_error "Please install the missing tools and try again."
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        log_error "AWS credentials not configured or invalid"
        log_error "Please run 'aws configure' and try again"
        exit 1
    fi
    
    log_success "All prerequisites satisfied"
}

create_s3_backend() {
    log_info "Creating S3 backend for Terraform state..."
    
    if aws s3 ls "s3://${S3_BUCKET}" 2>&1 | grep -q 'NoSuchBucket'; then
        aws s3api create-bucket \
            --bucket "${S3_BUCKET}" \
            --region "${AWS_REGION}" \
            $([ "${AWS_REGION}" != "us-east-1" ] && echo "--create-bucket-configuration LocationConstraint=${AWS_REGION}")
        
        # Enable versioning
        aws s3api put-bucket-versioning \
            --bucket "${S3_BUCKET}" \
            --versioning-configuration Status=Enabled
        
        # Enable encryption
        aws s3api put-bucket-encryption \
            --bucket "${S3_BUCKET}" \
            --server-side-encryption-configuration '{
                "Rules": [{
                    "ApplyServerSideEncryptionByDefault": {
                        "SSEAlgorithm": "AES256"
                    }
                }]
            }'
        
        log_success "S3 bucket created: ${S3_BUCKET}"
    else
        log_info "S3 bucket already exists: ${S3_BUCKET}"
    fi
    
    # Create DynamoDB table for state locking
    if ! aws dynamodb describe-table --table-name "terraform-state-lock-${ENVIRONMENT}" --region "${AWS_REGION}" &> /dev/null; then
        aws dynamodb create-table \
            --table-name "terraform-state-lock-${ENVIRONMENT}" \
            --attribute-definitions AttributeName=LockID,AttributeType=S \
            --key-schema AttributeName=LockID,KeyType=HASH \
            --billing-mode PAY_PER_REQUEST \
            --region "${AWS_REGION}"
        
        log_success "DynamoDB table created for state locking"
    else
        log_info "DynamoDB table already exists"
    fi
}

setup_terraform() {
    log_info "Setting up Terraform infrastructure..."
    
    cd terraform
    
    # Initialize Terraform
    log_info "Initializing Terraform..."
    terraform init \
        -backend-config="bucket=${S3_BUCKET}" \
        -backend-config="key=terraform.tfstate" \
        -backend-config="region=${AWS_REGION}" \
        -backend-config="dynamodb_table=terraform-state-lock-${ENVIRONMENT}"
    
    # Validate configuration
    log_info "Validating Terraform configuration..."
    terraform validate
    
    # Format code
    terraform fmt -check
    
    # Plan infrastructure
    log_info "Planning infrastructure changes..."
    terraform plan \
        -var="region=${AWS_REGION}" \
        -var="clusterName=${CLUSTER_NAME}" \
        -var="environment=${ENVIRONMENT}" \
        -out=tfplan
    
    # Apply infrastructure
    log_info "Applying infrastructure changes..."
    log_warning "This will create AWS resources and may incur costs"
    read -p "Do you want to continue? (yes/no): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        terraform apply tfplan
        log_success "Infrastructure created successfully"
    else
        log_warning "Infrastructure creation cancelled"
        exit 0
    fi
    
    # Save outputs
    terraform output -json > ../terraform-outputs.json
    
    cd ..
}

configure_kubectl() {
    log_info "Configuring kubectl for EKS cluster..."
    
    aws eks update-kubeconfig \
        --region "${AWS_REGION}" \
        --name "${CLUSTER_NAME}"
    
    # Verify connection
    if kubectl get nodes &> /dev/null; then
        log_success "kubectl configured successfully"
        kubectl get nodes
    else
        log_error "Failed to configure kubectl"
        exit 1
    fi
}

install_nginx_ingress() {
    log_info "Installing Nginx Ingress Controller..."
    
    # Add Helm repository
    helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
    helm repo update
    
    # Install Nginx Ingress
    if ! helm list -n ingress-nginx | grep -q ingress-nginx; then
        helm install ingress-nginx ingress-nginx/ingress-nginx \
            --create-namespace \
            --namespace ingress-nginx \
            --set controller.service.type=LoadBalancer \
            --set controller.metrics.enabled=true \
            --wait
        
        log_success "Nginx Ingress Controller installed"
    else
        log_info "Nginx Ingress Controller already installed"
    fi
    
    # Wait for Load Balancer
    log_info "Waiting for Load Balancer to be ready..."
    kubectl wait --namespace ingress-nginx \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/component=controller \
        --timeout=300s
    
    # Get Load Balancer URL
    INGRESS_URL=$(kubectl get svc -n ingress-nginx ingress-nginx-controller \
        -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
    log_success "Ingress URL: ${INGRESS_URL}"
    echo "${INGRESS_URL}" > ingress-url.txt
}

install_cert_manager() {
    log_info "Installing cert-manager for TLS certificates..."
    
    # Add Helm repository
    helm repo add jetstack https://charts.jetstack.io
    helm repo update
    
    # Install cert-manager
    if ! helm list -n cert-manager | grep -q cert-manager; then
        helm install cert-manager jetstack/cert-manager \
            --create-namespace \
            --namespace cert-manager \
            --version v1.13.2 \
            --set installCRDs=true \
            --wait
        
        log_success "cert-manager installed"
    else
        log_info "cert-manager already installed"
    fi
}

create_aws_secrets() {
    log_info "Creating secrets in AWS Secrets Manager..."
    
    # Database password
    if ! aws secretsmanager describe-secret --secret-id "${ENVIRONMENT}/vprofile/db-password" --region "${AWS_REGION}" &> /dev/null; then
        DB_PASSWORD=$(openssl rand -base64 32)
        aws secretsmanager create-secret \
            --name "${ENVIRONMENT}/vprofile/db-password" \
            --description "VProfile database password for ${ENVIRONMENT}" \
            --secret-string "${DB_PASSWORD}" \
            --region "${AWS_REGION}"
        log_success "Database password created in AWS Secrets Manager"
    else
        log_info "Database password already exists"
    fi
    
    # RabbitMQ password
    if ! aws secretsmanager describe-secret --secret-id "${ENVIRONMENT}/vprofile/rabbitmq-password" --region "${AWS_REGION}" &> /dev/null; then
        RMQ_PASSWORD=$(openssl rand -base64 32)
        aws secretsmanager create-secret \
            --name "${ENVIRONMENT}/vprofile/rabbitmq-password" \
            --description "VProfile RabbitMQ password for ${ENVIRONMENT}" \
            --secret-string "${RMQ_PASSWORD}" \
            --region "${AWS_REGION}"
        log_success "RabbitMQ password created in AWS Secrets Manager"
    else
        log_info "RabbitMQ password already exists"
    fi
}

install_external_secrets() {
    log_info "Installing External Secrets Operator..."
    
    # Add Helm repository
    helm repo add external-secrets https://charts.external-secrets.io
    helm repo update
    
    # Install External Secrets Operator
    if ! helm list -n external-secrets-system | grep -q external-secrets; then
        helm install external-secrets \
            external-secrets/external-secrets \
            --create-namespace \
            --namespace external-secrets-system \
            --set installCRDs=true \
            --wait
        
        log_success "External Secrets Operator installed"
    else
        log_info "External Secrets Operator already installed"
    fi
}

deploy_application() {
    log_info "Deploying VProfile application..."
    
    # Create namespace
    kubectl create namespace vprofile-${ENVIRONMENT} --dry-run=client -o yaml | kubectl apply -f -
    
    # Deploy using kubectl (will be replaced with Helm in Phase 2)
    kubectl apply -f kubernetes/ -n vprofile-${ENVIRONMENT}
    
    log_info "Waiting for application pods to be ready..."
    kubectl wait --for=condition=ready pod \
        --selector=app=vproapp \
        --timeout=300s \
        -n vprofile-${ENVIRONMENT} || log_warning "Application may not be ready yet"
    
    log_success "Application deployed"
}

initialize_database() {
    log_info "Initializing database..."
    
    # Wait for database pod
    kubectl wait --for=condition=ready pod \
        --selector=app=vprodb \
        --timeout=300s \
        -n vprofile-${ENVIRONMENT}
    
    # Get database pod name
    DB_POD=$(kubectl get pod -n vprofile-${ENVIRONMENT} -l app=vprodb -o jsonpath='{.items[0].metadata.name}')
    
    # Copy SQL file to pod
    kubectl cp db_backup.sql vprofile-${ENVIRONMENT}/${DB_POD}:/tmp/
    
    # Execute SQL file
    kubectl exec -n vprofile-${ENVIRONMENT} ${DB_POD} -- \
        mysql -u root -pvprodbpass accounts < /tmp/db_backup.sql || log_warning "Database may already be initialized"
    
    log_success "Database initialized"
}

display_summary() {
    log_success "=========================================="
    log_success "  VProfile GitOps Setup Complete!"
    log_success "=========================================="
    echo ""
    log_info "Environment: ${ENVIRONMENT}"
    log_info "Region: ${AWS_REGION}"
    log_info "Cluster Name: ${CLUSTER_NAME}"
    echo ""
    log_info "Ingress URL: $(cat ingress-url.txt 2>/dev/null || echo 'Not available')"
    echo ""
    log_info "Next steps:"
    echo "  1. Update your DNS to point to the Ingress URL"
    echo "  2. Configure SSL certificates (if using cert-manager)"
    echo "  3. Access the application at: http://$(cat ingress-url.txt 2>/dev/null || echo 'your-domain.com')"
    echo ""
    log_info "Useful commands:"
    echo "  kubectl get pods -n vprofile-${ENVIRONMENT}"
    echo "  kubectl logs -f deployment/vproapp -n vprofile-${ENVIRONMENT}"
    echo "  kubectl port-forward svc/my-app 8080:8080 -n vprofile-${ENVIRONMENT}"
    echo ""
}

cleanup_on_error() {
    log_error "Setup failed. Check the error messages above."
    log_info "To clean up resources, run: ./cleanup.sh"
    exit 1
}

################################################################################
# Main Script
################################################################################

main() {
    echo ""
    log_info "=========================================="
    log_info "  VProfile GitOps Automated Setup"
    log_info "=========================================="
    echo ""
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --skip-terraform)
                SKIP_TERRAFORM=true
                shift
                ;;
            --skip-k8s)
                SKIP_K8S=true
                shift
                ;;
            --environment)
                ENVIRONMENT="$2"
                shift 2
                ;;
            --region)
                AWS_REGION="$2"
                shift 2
                ;;
            --help)
                grep -E '^#' "$0" | sed 's/^# //'
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                exit 1
                ;;
        esac
    done
    
    # Set trap for errors
    trap cleanup_on_error ERR
    
    # Run setup steps
    check_prerequisites
    
    if [ "$SKIP_TERRAFORM" = false ]; then
        create_s3_backend
        setup_terraform
        configure_kubectl
    fi
    
    if [ "$SKIP_K8S" = false ]; then
        install_nginx_ingress
        install_cert_manager
        create_aws_secrets
        install_external_secrets
        deploy_application
        initialize_database
    fi
    
    display_summary
}

# Run main function
main "$@"
