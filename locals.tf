locals {
  name_prefix = "${var.app_name}-${var.environment}"

  # Azure AD SAML metadata URL
  azure_metadata_url = "https://login.microsoftonline.com/${var.azure_tenant_id}/federationmetadata/2007-06/federationmetadata.xml?appid=${var.azure_client_id}"

  # Filter out local zones (zones with "-" in name like "us-west-2-lax-1a")
  # If filtering results in empty list, fall back to all available zones
  filtered_azs = [
    for az in data.aws_availability_zones.available.names : az
    if length(regexall("-", az)) == 0
  ]
  standard_azs = length(local.filtered_azs) > 0 ? local.filtered_azs : data.aws_availability_zones.available.names

  # Common tags
  common_tags = {
    Name        = local.name_prefix
    Environment = var.environment
    ManagedBy   = "Terraform"
  }

  web_subdomain = "web.${var.domain_name}"
}
