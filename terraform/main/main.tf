terraform {
  required_providers {
    aws  = { source = "hashicorp/aws", version = ">= 6.0" }
    http = { source = "hashicorp/http" }
    helm = { source = "hashicorp/helm", version = "~> 3.0" }
  }
}

provider "aws" { region = var.region }

# Talks to the cluster as whoever runs terraform (admin_principal_arn),
# with a short-lived token from the AWS CLI
provider "helm" {
  kubernetes = {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.eks.cluster_name, "--region", var.region]
    }
  }
}

# vpc and subnets 
module "network" {
  source = "../modules/network"

  name            = var.vpc_name
  region          = var.region
  vpc_cidr        = var.vpc_cidr
  azs             = var.azs
  public_subnets  = var.public_subnets
  private_subnets = var.private_subnets
}

# eks cluster
module "eks" {
  source = "../modules/eks"

  project_name        = var.project_name
  cluster_name        = var.eks_cluster_name
  kubernetes_version  = var.kubernetes_version
  vpc_id              = module.network.vpc_id
  subnet_ids          = module.network.private_subnet_ids
  node_subnet_ids     = [module.network.private_subnet_ids_by_az[var.data_az]]
  node_instance_types = var.node_instance_types
  admin_ip            = local.my_ip
  admin_principal_arn = var.admin_principal_arn
}