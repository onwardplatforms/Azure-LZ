# Local values for common configuration
locals {
  # Common tags applied to all resources
  common_tags = {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "Terraform"
    CreatedDate = "2024-01-01"
    CostCenter  = var.cost_center
    Owner       = var.owner
  }

  # Naming convention
  naming_prefix = "${var.project_name}-${var.environment}"

  # Azure regions and availability zones
  primary_region     = var.primary_region
  availability_zones = ["1", "2", "3"]

  # Network configuration
  hub_vnet_cidr   = var.hub_vnet_cidr
  spoke_vnet_cidr = var.spoke_vnet_cidr

  # Hub subnets
  hub_firewall_subnet_cidr = var.hub_firewall_subnet_cidr
  hub_bastion_subnet_cidr  = var.hub_bastion_subnet_cidr
  hub_gateway_subnet_cidr  = var.hub_gateway_subnet_cidr

  # Spoke subnets
  spoke_frontend_subnet_cidr         = var.spoke_frontend_subnet_cidr
  spoke_backend_subnet_cidr          = var.spoke_backend_subnet_cidr
  spoke_appgw_subnet_cidr            = var.spoke_appgw_subnet_cidr
  spoke_private_endpoint_subnet_cidr = var.spoke_private_endpoint_subnet_cidr
}