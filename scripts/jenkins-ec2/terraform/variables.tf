# =============================================================================
# Variables — Jenkins EC2 Terraform Module
# =============================================================================

variable "aws_region" {
  description = "AWS region to deploy the Jenkins instance"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name used in resource tags (e.g. dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "vpc_id" {
  description = "VPC ID where the Jenkins instance will be deployed"
  type        = string
}

variable "subnet_id" {
  description = "Public subnet ID where the Jenkins instance will be placed"
  type        = string
}

variable "key_name" {
  description = "Name of the EC2 key pair for SSH access (must already exist in AWS)"
  type        = string
  default     = "jenkins-key"
}

variable "instance_type" {
  description = "EC2 instance type for Jenkins server"
  type        = string
  default     = "t3.medium"

  validation {
    condition     = contains(["t3.micro", "t3.small", "t3.medium", "t3.large"], var.instance_type)
    error_message = "Instance type must be one of: t3.micro, t3.small, t3.medium, t3.large."
  }
}

variable "volume_size" {
  description = "Root EBS volume size in GB (Jenkins data, Docker images, build artifacts)"
  type        = number
  default     = 30

  validation {
    condition     = var.volume_size >= 20 && var.volume_size <= 100
    error_message = "Volume size must be between 20 and 100 GB."
  }
}

variable "allowed_ssh_cidr" {
  description = "CIDR block allowed for SSH access — restrict to your IP (e.g. 1.2.3.4/32)"
  type        = string

  validation {
    condition     = can(cidrnetmask(var.allowed_ssh_cidr))
    error_message = "allowed_ssh_cidr must be a valid CIDR block (e.g. 1.2.3.4/32)."
  }
}
