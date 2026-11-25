# Argo CD: GitOps controller
# UI:
#   kubectl -n argocd port-forward svc/argocd-server 8080:443
# password:
#   kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d

resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  namespace        = "argocd"
  create_namespace = true

  values = [yamlencode({
    fullnameOverride = "argocd"
    dex = {
      enabled = false
    }
    configs = {
      params = {
        # TLS is terminated at the ALB later
        "server.insecure" = true
      }
    }
  })]

  # Nodes must be up for the pods to schedule.
  # ALB controller first: its webhook rejects Services/Ingresses created while it isn't ready
  depends_on = [module.eks, helm_release.aws_load_balancer_controller]
}
