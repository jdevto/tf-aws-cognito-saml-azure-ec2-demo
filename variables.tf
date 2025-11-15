variable "azure_tenant_id" {
  description = "Azure AD tenant ID"
  type        = string
}

variable "azure_client_id" {
  description = "Azure AD application client ID"
  type        = string
}

variable "domain_name" {
  description = "Domain name"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "cognito_domain_prefix" {
  description = "Prefix for Cognito hosted UI domain"
  type        = string
  default     = ""
}

variable "app_name" {
  description = "Application name for resource naming"
  type        = string
  default     = "cognito-saml"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}
