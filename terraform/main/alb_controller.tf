# AWS Load Balancer Controller: watches Ingress objects and creates the ALBs.
# No ALB exists until you apply an Ingress with ingressClassName: alb.

locals {
  lbc_namespace       = "kube-system"
  lbc_service_account = "aws-load-balancer-controller"
}

# IAM role for the controller, attached to its ServiceAccount via Pod Identity
module "alb_controller_pod_identity" {
  source = "../modules/pod_identity"

  name                            = "${var.project_name}-aws-lb-controller"
  attach_aws_lb_controller_policy = true

  cluster_name    = module.eks.cluster_name
  namespace       = local.lbc_namespace
  service_account = local.lbc_service_account
}

resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.alb_controller_chart_version
  namespace  = local.lbc_namespace

  values = [yamlencode({
    clusterName = module.eks.cluster_name
    # Set explicitly so the controller never has to ask EC2 instance metadata
    region = var.region
    vpcId  = module.network.vpc_id
    serviceAccount = {
      create = true
      name   = local.lbc_service_account
    }
  })]

  # module.eks: nodes and the pod-identity-agent add-on must be up for the pods to schedule.
  # pod identity: credentials must exist before the pods start, or they crash-loop on AccessDenied
  depends_on = [module.eks, module.alb_controller_pod_identity]
}

