# Project Configuration
variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "azure-lz"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "prod"
}

variable "cost_center" {
  description = "Cost center for resource tagging"
  type        = string
  default     = "IT"
}

variable "owner" {
  description = "Owner of the resources"
  type        = string
  default     = "Platform Team"
}

# Regional Configuration
variable "primary_region" {
  description = "Primary Azure region"
  type        = string
  default     = "East US 2"
}

# Network Configuration - Hub VNet
variable "hub_vnet_cidr" {
  description = "CIDR block for hub virtual network"
  type        = string
  default     = "10.0.0.0/16"
}

variable "hub_firewall_subnet_cidr" {
  description = "CIDR block for Azure Firewall subnet (must be /26)"
  type        = string
  default     = "10.0.1.0/26"
}

variable "hub_bastion_subnet_cidr" {
  description = "CIDR block for Azure Bastion subnet (must be /27 or larger)"
  type        = string
  default     = "10.0.2.0/27"
}

variable "hub_gateway_subnet_cidr" {
  description = "CIDR block for Gateway subnet"
  type        = string
  default     = "10.0.3.0/27"
}

# Network Configuration - Spoke VNet
variable "spoke_vnet_cidr" {
  description = "CIDR block for spoke virtual network"
  type        = string
  default     = "10.1.0.0/16"
}

variable "spoke_frontend_subnet_cidr" {
  description = "CIDR block for frontend subnet"
  type        = string
  default     = "10.1.1.0/24"
}

variable "spoke_backend_subnet_cidr" {
  description = "CIDR block for backend subnet"
  type        = string
  default     = "10.1.2.0/24"
}

variable "spoke_appgw_subnet_cidr" {
  description = "CIDR block for Application Gateway subnet"
  type        = string
  default     = "10.1.3.0/24"
}

variable "spoke_private_endpoint_subnet_cidr" {
  description = "CIDR block for private endpoints subnet"
  type        = string
  default     = "10.1.4.0/24"
}

# Virtual Machine Configuration
variable "vm_admin_username" {
  description = "Admin username for virtual machines"
  type        = string
  default     = "azureadmin"
}

variable "vm_admin_password" {
  description = "Admin password for virtual machines"
  type        = string
  sensitive   = true
  default     = null
}

variable "frontend_vm_size" {
  description = "Size of frontend virtual machines"
  type        = string
  default     = "Standard_B2s"
}

variable "backend_vm_size" {
  description = "Size of backend virtual machines"
  type        = string
  default     = "Standard_B2s"
}

# Scale Set Configuration
variable "frontend_instance_count" {
  description = "Number of instances in frontend scale set"
  type        = number
  default     = 3
}

variable "backend_instance_count" {
  description = "Number of instances in backend scale set"
  type        = number
  default     = 3
}

# Security Configuration
variable "allowed_ip_ranges" {
  description = "IP ranges allowed to access resources"
  type        = list(string)
  default     = ["0.0.0.0/0"] # Restrict this in production
}

variable "enable_ddos_protection" {
  description = "Enable DDoS protection for virtual networks"
  type        = bool
  default     = true
}

# Monitoring Configuration
variable "log_analytics_retention_days" {
  description = "Log Analytics workspace retention period in days"
  type        = number
  default     = 30
}