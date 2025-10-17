# ===================================================================
# OUTPUTS - KEY RESOURCE INFORMATION
# ===================================================================

# Platform Landing Zone Outputs
output "platform_resource_group_name" {
  description = "Name of the platform landing zone resource group"
  value       = azurerm_resource_group.platform.name
}

output "hub_vnet_name" {
  description = "Name of the hub virtual network"
  value       = azurerm_virtual_network.hub.name
}

output "hub_vnet_id" {
  description = "ID of the hub virtual network"
  value       = azurerm_virtual_network.hub.id
}

output "azure_firewall_name" {
  description = "Name of the Azure Firewall"
  value       = azurerm_firewall.main.name
}

output "azure_firewall_private_ip" {
  description = "Private IP address of the Azure Firewall"
  value       = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

output "azure_firewall_public_ip" {
  description = "Public IP address of the Azure Firewall"
  value       = azurerm_public_ip.firewall.ip_address
}

output "azure_bastion_name" {
  description = "Name of the Azure Bastion"
  value       = azurerm_bastion_host.main.name
}

# Application Landing Zone Outputs
output "application_resource_group_name" {
  description = "Name of the application landing zone resource group"
  value       = azurerm_resource_group.application.name
}

output "spoke_vnet_name" {
  description = "Name of the spoke virtual network"
  value       = azurerm_virtual_network.spoke.name
}

output "spoke_vnet_id" {
  description = "ID of the spoke virtual network"
  value       = azurerm_virtual_network.spoke.id
}

# Application Gateway Outputs
output "application_gateway_name" {
  description = "Name of the Application Gateway"
  value       = azurerm_application_gateway.main.name
}

output "application_gateway_public_ip" {
  description = "Public IP address of the Application Gateway"
  value       = azurerm_public_ip.appgw.ip_address
}

output "application_gateway_fqdn" {
  description = "FQDN of the Application Gateway"
  value       = azurerm_public_ip.appgw.fqdn
}

output "application_url" {
  description = "URL to access the application"
  value       = "http://${azurerm_public_ip.appgw.ip_address}"
}

# Load Balancer Outputs
output "internal_load_balancer_name" {
  description = "Name of the internal load balancer"
  value       = azurerm_lb.internal.name
}

output "internal_load_balancer_private_ip" {
  description = "Private IP address of the internal load balancer"
  value       = azurerm_lb.internal.frontend_ip_configuration[0].private_ip_address
}

# VM Scale Set Outputs
output "frontend_scale_set_name" {
  description = "Name of the frontend VM scale set"
  value       = azurerm_linux_virtual_machine_scale_set.frontend.name
}

output "backend_scale_set_name" {
  description = "Name of the backend VM scale set"
  value       = azurerm_linux_virtual_machine_scale_set.backend.name
}

output "vm_admin_username" {
  description = "Admin username for virtual machines"
  value       = var.vm_admin_username
}

# Security Outputs
output "key_vault_name" {
  description = "Name of the Azure Key Vault"
  value       = azurerm_key_vault.main.name
}

output "key_vault_uri" {
  description = "URI of the Azure Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

# Monitoring Outputs
output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.name
}

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.workspace_id
}

output "application_insights_name" {
  description = "Name of the Application Insights instance"
  value       = azurerm_application_insights.main.name
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = azurerm_application_insights.main.instrumentation_key
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

# Network Outputs
output "subnet_ids" {
  description = "IDs of all subnets"
  value = {
    hub_firewall            = azurerm_subnet.firewall.id
    hub_bastion             = azurerm_subnet.bastion.id
    hub_gateway             = azurerm_subnet.gateway.id
    spoke_appgw             = azurerm_subnet.appgw.id
    spoke_frontend          = azurerm_subnet.frontend.id
    spoke_backend           = azurerm_subnet.backend.id
    spoke_private_endpoints = azurerm_subnet.private_endpoints.id
  }
}

# Resource Group IDs
output "resource_group_ids" {
  description = "IDs of all resource groups"
  value = {
    platform    = azurerm_resource_group.platform.id
    application = azurerm_resource_group.application.id
  }
}

# Deployment Information
output "deployment_region" {
  description = "Azure region where resources are deployed"
  value       = local.primary_region
}

output "availability_zones" {
  description = "Availability zones used for deployment"
  value       = local.availability_zones
}

output "common_tags" {
  description = "Common tags applied to all resources"
  value       = local.common_tags
}