output "vpc_id" {
  value = module.vpc.vpc_id
}

output "vpc_cidr" {
  value = module.vpc.vpc_cidr_block
}

output "public_subnet_ids" {
  description = "In the order of var.azs"
  value       = module.vpc.public_subnets
}

output "private_subnet_ids" {
  description = "In the order of var.azs"
  value       = module.vpc.private_subnets
}

output "private_subnet_ids_by_az" {
  value = zipmap(var.azs, module.vpc.private_subnets)
}