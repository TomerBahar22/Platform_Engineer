# network variable
variable "region" {
  description = "AWS region for every resource in this stack"
  type        = string
  default     = "eu-north-1"
}

variable "vpc_name" {
  description = "VPC Name tag; also the prefix of every network resource name"
  type        = string
  default     = "eks-vpc"
}

variable "vpc_cidr" {
  description = "VPC address range; every subnet below must fit inside it"
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "AZs to use, one public and one private subnet each; the first one gets the NAT gateway"
  type        = list(string)
  default     = ["eu-north-1a", "eu-north-1b"]
}

variable "public_subnets" {
  description = "Public subnet CIDRs, one per AZ in azs order. Small: only the NAT gateway and ALB ENIs live here"
  type        = list(string)
  default     = ["10.0.0.0/24", "10.0.1.0/24"]
}

variable "private_subnets" {
  description = "Private subnet CIDRs, one per AZ in azs order. Large: the VPC CNI gives every pod its own VPC IP"
  type        = list(string)
  default     = ["10.0.16.0/20", "10.0.32.0/20"]
}

variable "data_az" {
  description = "AZ of the persistent data volumes (must match data_az in ../../persistent). GitLab, Jenkins and the node group run here"
  type        = string
  default     = "eu-north-1a"

  validation {
    condition     = contains(var.azs, var.data_az)
    error_message = "data_az must be one of azs."
  }
}

# eks variable
variable "project_name" {
  description = "Prefix for IAM role names. Must match the persistent stack: its resources are looked up by name"
  type        = string
  default     = "weather-app"
}

variable "eks_cluster_name" {
  description = "EKS cluster name; also used for the node role name and Karpenter's discovery tags"
  type        = string
  default     = "project-eks-cluster"
}

variable "kubernetes_version" {
  description = "EKS control plane version"
  type        = string
  default     = "1.35"
}

variable "node_instance_types" {
  description = "Spot instance types for the node group. Several types = several spot pools; all 8 GiB (4 GiB types run out of memory)"
  type        = list(string)
  default     = ["t3.large", "m5.large", "m6i.large"]
}

variable "alb_controller_chart_version" {
  description = "aws-load-balancer-controller Helm chart version (https://aws.github.io/eks-charts)"
  type        = string
  default     = "3.6.3"
}

variable "domain_name" {
  description = "Route 53 hosted zone; ExternalDNS may only change records in it"
  type        = string
}

variable "pg_namespace" {
  description = "Namespace of the CloudNativePG cluster"
  type        = string
  default     = "postgres"
}

variable "pg_cluster_name" {
  description = "CloudNativePG Cluster name; CNPG creates a ServiceAccount with this name, which gets the backup bucket"
  type        = string
  default     = "weather-pg"
}

variable "admin_ip" {
  description = "Only IP allowed to reach the public EKS endpoint. Empty = detect this machine's public IP; CI passes the deployed one"
  type        = string
  default     = ""
}

variable "admin_principal_arn" {
  description = "IAM user or role that gets cluster-admin"
  type        = string
}