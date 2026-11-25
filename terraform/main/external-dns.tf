# Route 53 permissions for ExternalDNS, bound to its ServiceAccount via Pod Identity.
data "aws_route53_zone" "main" {
  name = var.domain_name
}

module "external_dns_pod_identity" {
  source = "../modules/pod_identity"

  name = "${var.project_name}-external-dns"
  inline_policies = {
    route53 = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Sid      = "ChangeRecordsInOurZone"
          Effect   = "Allow"
          Action   = ["route53:ChangeResourceRecordSets"]
          Resource = [data.aws_route53_zone.main.arn]
        },
        {
          Sid    = "ReadZonesAndRecords"
          Effect = "Allow"
          Action = [
            "route53:ListHostedZones",
            "route53:ListResourceRecordSets",
            "route53:ListTagsForResource",
            "route53:ListTagsForResources",
          ]
          Resource = ["*"]
        },
      ]
    })
  }

  cluster_name    = module.eks.cluster_name
  namespace       = "external-dns"
  service_account = "external-dns"
}