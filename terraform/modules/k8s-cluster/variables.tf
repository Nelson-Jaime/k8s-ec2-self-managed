variable "project" {
  description = "Project name — used as a prefix for all resource names"
  type        = string
}

variable "env" {
  description = "Environment name (mgmt, staging, prod)"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC where cluster resources will be created"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for placing EC2 instances and the NLB"
  type        = list(string)
}

variable "vpc_cidr" {
  description = "VPC CIDR block — used to restrict intra-cluster SG rules"
  type        = string
}

variable "cp_count" {
  description = "Number of control plane nodes (1 for single, 3 for HA)"
  type        = number
  default     = 1

  validation {
    condition     = contains([1, 3], var.cp_count)
    error_message = "cp_count must be 1 (single) or 3 (HA)."
  }
}

variable "worker_count" {
  description = "Number of worker nodes"
  type        = number
  default     = 1
}

variable "cp_instance_type" {
  description = "EC2 instance type for control plane nodes"
  type        = string
  default     = "t3.medium"
}

variable "worker_instance_type" {
  description = "EC2 instance type for worker nodes"
  type        = string
  default     = "t3.small"
}

variable "ssh_public_key" {
  description = "SSH public key material for the EC2 key pair (used by Ansible)"
  type        = string
  sensitive   = true
}

variable "ami_id" {
  description = "Ubuntu 22.04 LTS AMI ID for the target region"
  type        = string
}

variable "api_allowed_cidr" {
  description = "CIDR allowed to reach the Kubernetes API server on port 6443. Use 0.0.0.0/0 for playground; restrict to VPN/bastion CIDR in production."
  type        = string
  default     = "0.0.0.0/0"
}

variable "ssh_allowed_cidr" {
  description = "CIDR allowed to SSH into cluster nodes for Ansible. Use 0.0.0.0/0 for playground; restrict to your management IP/CIDR in production."
  type        = string
  default     = "0.0.0.0/0"
}

variable "nlb_internal" {
  description = "Set to true to make the API server NLB internal (recommended for production). False exposes the NLB publicly."
  type        = bool
  default     = false
}
