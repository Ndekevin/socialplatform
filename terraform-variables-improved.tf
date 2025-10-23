################################################################################
# VProfile GitOps - Terraform Variables
################################################################################

variable "region" {
  description = "AWS region for infrastructure deployment"
  type        = string
  default     = "us-east-1"
}

variable "clusterName" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "vprofile-eks"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
  
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

################################################################################
# VPC Configuration
################################################################################

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "172.20.0.0/16"
}

variable "vpc_name" {
  description = "Name of the VPC"
  type        = string
  default     = "vprofile-eks"
}

variable "availability_zones_count" {
  description = "Number of availability zones to use"
  type        = number
  default     = 3
  
  validation {
    condition     = var.availability_zones_count >= 2 && var.availability_zones_count <= 3
    error_message = "Must use 2 or 3 availability zones for high availability."
  }
}

variable "private_subnets" {
  description = "List of private subnet CIDR blocks"
  type        = list(string)
  default     = ["172.20.1.0/24", "172.20.2.0/24", "172.20.3.0/24"]
}

variable "public_subnets" {
  description = "List of public subnet CIDR blocks"
  type        = list(string)
  default     = ["172.20.4.0/24", "172.20.5.0/24", "172.20.6.0/24"]
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway for private subnets"
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway (cost optimization for dev)"
  type        = bool
  default     = true
}

variable "enable_dns_hostnames" {
  description = "Enable DNS hostnames in the VPC"
  type        = bool
  default     = true
}

################################################################################
# EKS Cluster Configuration
################################################################################

variable "cluster_version" {
  description = "Kubernetes version for EKS cluster"
  type        = string
  default     = "1.28"
}

variable "cluster_endpoint_public_access" {
  description = "Enable public access to cluster endpoint"
  type        = bool
  default     = true
}

variable "cluster_endpoint_private_access" {
  description = "Enable private access to cluster endpoint"
  type        = bool
  default     = false
}

variable "enable_cluster_creator_admin_permissions" {
  description = "Grant cluster creator admin permissions"
  type        = bool
  default     = true
}

################################################################################
# EKS Node Group Configuration
################################################################################

variable "node_group_ami_type" {
  description = "AMI type for EKS node groups"
  type        = string
  default     = "AL2_x86_64"
  
  validation {
    condition     = contains(["AL2_x86_64", "AL2_ARM_64", "BOTTLEROCKET_x86_64"], var.node_group_ami_type)
    error_message = "Invalid AMI type specified."
  }
}

variable "node_group_1_name" {
  description = "Name for node group 1"
  type        = string
  default     = "node-group-1"
}

variable "node_group_1_instance_types" {
  description = "Instance types for node group 1"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_group_1_min_size" {
  description = "Minimum number of nodes in node group 1"
  type        = number
  default     = 1
}

variable "node_group_1_max_size" {
  description = "Maximum number of nodes in node group 1"
  type        = number
  default     = 3
}

variable "node_group_1_desired_size" {
  description = "Desired number of nodes in node group 1"
  type        = number
  default     = 2
}

variable "node_group_2_name" {
  description = "Name for node group 2"
  type        = string
  default     = "node-group-2"
}

variable "node_group_2_instance_types" {
  description = "Instance types for node group 2"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_group_2_min_size" {
  description = "Minimum number of nodes in node group 2"
  type        = number
  default     = 1
}

variable "node_group_2_max_size" {
  description = "Maximum number of nodes in node group 2"
  type        = number
  default     = 2
}

variable "node_group_2_desired_size" {
  description = "Desired number of nodes in node group 2"
  type        = number
  default     = 1
}

variable "node_disk_size" {
  description = "Disk size in GB for EKS nodes"
  type        = number
  default     = 20
}

################################################################################
# RDS Configuration (Optional - for managed MySQL)
################################################################################

variable "enable_rds" {
  description = "Enable RDS MySQL instance instead of containerized database"
  type        = bool
  default     = false
}

variable "rds_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "rds_allocated_storage" {
  description = "Allocated storage for RDS in GB"
  type        = number
  default     = 20
}

variable "rds_engine_version" {
  description = "MySQL engine version"
  type        = string
  default     = "8.0"
}

variable "rds_database_name" {
  description = "Name of the initial database"
  type        = string
  default     = "accounts"
}

variable "rds_username" {
  description = "Master username for RDS"
  type        = string
  default     = "vprofile"
}

variable "rds_multi_az" {
  description = "Enable Multi-AZ deployment for RDS"
  type        = bool
  default     = false
}

variable "rds_backup_retention_period" {
  description = "Number of days to retain backups"
  type        = number
  default     = 7
}

################################################################################
# ElastiCache Configuration (Optional - for managed Memcached)
################################################################################

variable "enable_elasticache" {
  description = "Enable ElastiCache Memcached instead of containerized memcached"
  type        = bool
  default     = false
}

variable "elasticache_node_type" {
  description = "ElastiCache node type"
  type        = string
  default     = "cache.t3.micro"
}

variable "elasticache_num_cache_nodes" {
  description = "Number of cache nodes"
  type        = number
  default     = 1
}

variable "elasticache_engine_version" {
  description = "Memcached engine version"
  type        = string
  default     = "1.6.17"
}

################################################################################
# Amazon MQ Configuration (Optional - for managed RabbitMQ)
################################################################################

variable "enable_amazon_mq" {
  description = "Enable Amazon MQ for RabbitMQ instead of containerized RabbitMQ"
  type        = bool
  default     = false
}

variable "mq_instance_type" {
  description = "Amazon MQ instance type"
  type        = string
  default     = "mq.t3.micro"
}

variable "mq_engine_version" {
  description = "RabbitMQ engine version"
  type        = string
  default     = "3.11.20"
}

variable "mq_deployment_mode" {
  description = "Deployment mode (SINGLE_INSTANCE or CLUSTER_MULTI_AZ)"
  type        = string
  default     = "SINGLE_INSTANCE"
}

################################################################################
# Monitoring Configuration
################################################################################

variable "enable_cloudwatch_logs" {
  description = "Enable CloudWatch logs for EKS"
  type        = bool
  default     = true
}

variable "cloudwatch_log_retention_days" {
  description = "Number of days to retain CloudWatch logs"
  type        = number
  default     = 7
}

################################################################################
# Tags
################################################################################

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "VProfile"
    ManagedBy   = "Terraform"
  }
}

################################################################################
# Cost Optimization
################################################################################

variable "use_spot_instances" {
  description = "Use spot instances for node groups (not recommended for production)"
  type        = bool
  default     = false
}

variable "spot_max_price" {
  description = "Maximum price for spot instances"
  type        = string
  default     = ""  # Empty string means on-demand price
}
