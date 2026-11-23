variable "name" {
  description = "IAM role name"
  type        = string
}

variable "inline_policies" {
  description = "Policy JSON documents written for this role (map key = label)"
  type        = map(string)
  default     = {}
}

variable "managed_policy_arns" {
  description = "Existing policy ARNs to attach (map key = a short label)"
  type        = map(string)
  default     = {}
}

variable "attach_aws_lb_controller_policy" {
  description = "Attach the IAM policy the AWS Load Balancer Controller needs"
  type        = bool
  default     = false
}

variable "create_association" {
  description = "Create the Pod Identity association. Set false when something else (e.g. an EKS add-on) creates it."
  type        = bool
  default     = true

  validation {
    condition     = !var.create_association || (var.cluster_name != null && var.namespace != null && var.service_account != null)
    error_message = "create_association = true needs cluster_name, namespace and service_account."
  }
}

variable "cluster_name" {
  type    = string
  default = null
}

variable "namespace" {
  type    = string
  default = null
}

variable "service_account" {
  type    = string
  default = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
