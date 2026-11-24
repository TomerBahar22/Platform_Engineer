output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  description = "Base64 CA cert; the helm provider needs it to talk to the API server"
  value       = module.eks.cluster_certificate_authority_data
}

output "node_security_group_id" {
  value = module.eks.node_security_group_id
}

output "cluster_security_group_id" {
  description = "Add API server (443) access rules to it if something outside the cluster needs the API"
  value       = module.eks.cluster_security_group_id
}