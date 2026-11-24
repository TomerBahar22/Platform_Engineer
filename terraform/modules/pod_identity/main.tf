# One IAM role for one Kubernetes ServiceAccount through EKS Pod Identity,
module "this" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.0"

  name            = var.name
  use_name_prefix = false

  # Permissions written for this role. The module merges all documents into
  # ONE customer-managed policy, so Sids must be unique across them.
  attach_custom_policy    = length(var.inline_policies) > 0
  source_policy_documents = values(var.inline_policies)

  # The registry module's maintained policy for the AWS Load Balancer Controller
  attach_aws_lb_controller_policy = var.attach_aws_lb_controller_policy

  # AWS-managed or customer-managed policies (map key = a short label)
  additional_policy_arns = var.managed_policy_arns

  associations = var.create_association ? {
    this = {
      cluster_name    = var.cluster_name
      namespace       = var.namespace
      service_account = var.service_account
    }
  } : {}

  tags = var.tags
}
