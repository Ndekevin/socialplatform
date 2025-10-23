#!/bin/bash

################################################################################
# VProfile GitOps - Cleanup Script
################################################################################
# This script removes all infrastructure and resources created by the setup
# 
# Usage:
#   ./cleanup.sh [OPTIONS]
#
# Options:
#   --environment       Environment to clean up (dev/staging/prod) [default: dev]
#   --region            AWS region [default: us-east-1]
#   --keep-state        Keep S3 bucket and state files
#   --yes               Skip confirmation prompts
#   --help              Show this help message
#
################################################################################

set -e  # Exit on error

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Default configuration
ENVIRONMENT="${ENVIRONMENT:-dev}"
AWS_REGION="${AWS_REGION:-us-east-1}"
CLUSTER_NAME="vprofile-eks-${ENVIRONMENT}"
S3_BUCKET="vprofile-terraform-state-${ENVIRONMENT}"
KEEP_STATE=false
AUTO_APPROVE=false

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

confirm() {
    if [ "$AUTO_APPROVE" = true ]; then
        return 0
    fi
    
    local message="$1"
    read -p "${message} (yes/no): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        return 0
    else
        return 1
    fi
}

################################################################################
# Cleanup Functions
################################################################################

cleanup_kubernetes_resources() {
    log_info "Cleaning up Kubernetes resources..."
    
    if ! kubectl config get-contexts | grep -q "${CLUSTER_NAME}"; then
        log_warning "Cluster context not found, skipping Kubernetes cleanup"
        return
    fi
    
    # Delete application namespace
    if kubectl get namespace "vprofile-${ENVIRONMENT}" &> /dev/null; then
        log_info "Deleting namespace vprofile-${ENVIRONMENT}..."
        kubectl delete namespace "vprofile-${ENVIRONMENT}" --timeout=5m || log_warning "Failed to delete namespace"
    fi
    
    # Delete ingress controller
    if helm list -n ingress-nginx | grep -q ingress-nginx; then
        log_info "Deleting Nginx Ingress Controller..."
        helm uninstall ingress-nginx -n ingress-nginx || log_warning "Failed to uninstall ingress-nginx"
        kubectl delete namespace ingress-nginx || log_warning "Failed to delete namespace"
    fi
    
    # Delete cert-manager
    if helm list -n cert-manager | grep -q cert-manager; then
        log_info "Deleting cert-manager..."
        helm uninstall cert-manager -n cert-manager || log_warning "Failed to uninstall cert-manager"
        kubectl delete namespace cert-manager || log_warning "Failed to delete namespace"
    fi
    
    # Delete external secrets operator
    if helm list -n external-secrets-system | grep -q external-secrets; then
        log_info "Deleting External Secrets Operator..."
        helm uninstall external-secrets -n external-secrets-system || log_warning "Failed to uninstall external-secrets"
        kubectl delete namespace external-secrets-system || log_warning "Failed to delete namespace"
    fi
    
    # Wait for LoadBalancer cleanup
    log_info "Waiting for LoadBalancers to be cleaned up (this may take a few minutes)..."
    sleep 60
    
    log_success "Kubernetes resources cleaned up"
}

cleanup_terraform() {
    log_info "Destroying Terraform infrastructure..."
    
    cd terraform || {
        log_error "Terraform directory not found"
        return 1
    }
    
    # Initialize Terraform (if not already)
    terraform init \
        -backend-config="bucket=${S3_BUCKET}" \
        -backend-config="key=terraform.tfstate" \
        -backend-config="region=${AWS_REGION}" \
        -backend-config="dynamodb_table=terraform-state-lock-${ENVIRONMENT}" || log_warning "Terraform init failed"
    
    # Destroy infrastructure
    if confirm "Destroy Terraform infrastructure? This will delete VPC, EKS, and all related resources."; then
        terraform destroy \
            -var="region=${AWS_REGION}" \
            -var="clusterName=${CLUSTER_NAME}" \
            -var="environment=${ENVIRONMENT}" \
            -auto-approve || log_warning "Terraform destroy had errors"
        
        log_success "Terraform infrastructure destroyed"
    else
        log_warning "Terraform destroy skipped"
    fi
    
    cd ..
}

cleanup_aws_secrets() {
    log_info "Deleting AWS Secrets Manager secrets..."
    
    # Database password
    if aws secretsmanager describe-secret --secret-id "${ENVIRONMENT}/vprofile/db-password" --region "${AWS_REGION}" &> /dev/null; then
        aws secretsmanager delete-secret \
            --secret-id "${ENVIRONMENT}/vprofile/db-password" \
            --force-delete-without-recovery \
            --region "${AWS_REGION}" || log_warning "Failed to delete db-password secret"
    fi
    
    # RabbitMQ password
    if aws secretsmanager describe-secret --secret-id "${ENVIRONMENT}/vprofile/rabbitmq-password" --region "${AWS_REGION}" &> /dev/null; then
        aws secretsmanager delete-secret \
            --secret-id "${ENVIRONMENT}/vprofile/rabbitmq-password" \
            --force-delete-without-recovery \
            --region "${AWS_REGION}" || log_warning "Failed to delete rabbitmq-password secret"
    fi
    
    log_success "AWS Secrets deleted"
}

cleanup_s3_state() {
    if [ "$KEEP_STATE" = true ]; then
        log_info "Keeping S3 state bucket as requested"
        return
    fi
    
    log_info "Cleaning up S3 state bucket..."
    
    if aws s3 ls "s3://${S3_BUCKET}" &> /dev/null; then
        if confirm "Delete S3 bucket ${S3_BUCKET}? This will remove all Terraform state."; then
            # Empty bucket
            aws s3 rm "s3://${S3_BUCKET}" --recursive || log_warning "Failed to empty bucket"
            
            # Delete bucket
            aws s3api delete-bucket --bucket "${S3_BUCKET}" --region "${AWS_REGION}" || log_warning "Failed to delete bucket"
            
            log_success "S3 bucket deleted"
        else
            log_warning "S3 bucket deletion skipped"
        fi
    else
        log_info "S3 bucket does not exist"
    fi
    
    # Delete DynamoDB table
    if aws dynamodb describe-table --table-name "terraform-state-lock-${ENVIRONMENT}" --region "${AWS_REGION}" &> /dev/null; then
        if confirm "Delete DynamoDB state lock table?"; then
            aws dynamodb delete-table \
                --table-name "terraform-state-lock-${ENVIRONMENT}" \
                --region "${AWS_REGION}" || log_warning "Failed to delete DynamoDB table"
            
            log_success "DynamoDB table deleted"
        fi
    fi
}

cleanup_local_files() {
    log_info "Cleaning up local files..."
    
    # Remove generated files
    rm -f terraform-outputs.json
    rm -f ingress-url.txt
    rm -f kubeconfig
    
    # Remove kubectl context
    kubectl config delete-context "arn:aws:eks:${AWS_REGION}:*:cluster/${CLUSTER_NAME}" &> /dev/null || true
    
    log_success "Local files cleaned up"
}

################################################################################
# Main Script
################################################################################

main() {
    echo ""
    log_warning "=========================================="
    log_warning "  VProfile GitOps Cleanup"
    log_warning "=========================================="
    echo ""
    log_warning "This will DELETE all resources for environment: ${ENVIRONMENT}"
    echo ""
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --environment)
                ENVIRONMENT="$2"
                CLUSTER_NAME="vprofile-eks-${ENVIRONMENT}"
                S3_BUCKET="vprofile-terraform-state-${ENVIRONMENT}"
                shift 2
                ;;
            --region)
                AWS_REGION="$2"
                shift 2
                ;;
            --keep-state)
                KEEP_STATE=true
                shift
                ;;
            --yes)
                AUTO_APPROVE=true
                shift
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
    
    # Final confirmation
    if ! confirm "Are you sure you want to proceed with cleanup?"; then
        log_info "Cleanup cancelled"
        exit 0
    fi
    
    echo ""
    log_info "Starting cleanup process..."
    echo ""
    
    # Run cleanup steps
    cleanup_kubernetes_resources
    cleanup_terraform
    cleanup_aws_secrets
    cleanup_s3_state
    cleanup_local_files
    
    echo ""
    log_success "=========================================="
    log_success "  Cleanup Complete!"
    log_success "=========================================="
    echo ""
    log_info "All resources for environment '${ENVIRONMENT}' have been removed."
    
    if [ "$KEEP_STATE" = true ]; then
        log_info "S3 state bucket preserved: ${S3_BUCKET}"
    fi
    
    echo ""
}

# Run main function
main "$@"
