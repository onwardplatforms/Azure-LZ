# ===================================================================
# APPLICATION LANDING ZONE - SPOKE NETWORK AND WORKLOAD RESOURCES
# ===================================================================

# Resource Group for Application Landing Zone
resource "azurerm_resource_group" "application" {
  name     = "${local.naming_prefix}-application-rg"
  location = local.primary_region
  tags     = local.common_tags
}

# Spoke Virtual Network
resource "azurerm_virtual_network" "spoke" {
  name                = "${local.naming_prefix}-spoke-vnet"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name
  address_space       = [local.spoke_vnet_cidr]
  dns_servers         = ["168.63.129.16"] # Azure DNS, will be overridden by hub DNS

  dynamic "ddos_protection_plan" {
    for_each = var.enable_ddos_protection ? [1] : []
    content {
      id     = azurerm_network_ddos_protection_plan.main[0].id
      enable = true
    }
  }

  tags = local.common_tags
}

# Application Gateway Subnet
resource "azurerm_subnet" "appgw" {
  name                 = "${local.naming_prefix}-appgw-snet"
  resource_group_name  = azurerm_resource_group.application.name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [local.spoke_appgw_subnet_cidr]
}

# Frontend Subnet
resource "azurerm_subnet" "frontend" {
  name                 = "${local.naming_prefix}-frontend-snet"
  resource_group_name  = azurerm_resource_group.application.name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [local.spoke_frontend_subnet_cidr]
}

# Backend Subnet
resource "azurerm_subnet" "backend" {
  name                 = "${local.naming_prefix}-backend-snet"
  resource_group_name  = azurerm_resource_group.application.name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [local.spoke_backend_subnet_cidr]
}

# Private Endpoints Subnet
resource "azurerm_subnet" "private_endpoints" {
  name                 = "${local.naming_prefix}-pe-snet"
  resource_group_name  = azurerm_resource_group.application.name
  virtual_network_name = azurerm_virtual_network.spoke.name
  address_prefixes     = [local.spoke_private_endpoint_subnet_cidr]

  private_endpoint_network_policies = "Disabled"
}

# Network Security Group for Frontend Subnet
resource "azurerm_network_security_group" "frontend" {
  name                = "${local.naming_prefix}-frontend-nsg"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name

  security_rule {
    name                       = "AllowHTTPSInbound"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowHTTPInbound"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags
}

# Network Security Group for Backend Subnet
resource "azurerm_network_security_group" "backend" {
  name                = "${local.naming_prefix}-backend-nsg"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name

  security_rule {
    name                       = "AllowFrontendInbound"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = local.spoke_frontend_subnet_cidr
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags
}

# Associate NSGs with Subnets
resource "azurerm_subnet_network_security_group_association" "frontend" {
  subnet_id                 = azurerm_subnet.frontend.id
  network_security_group_id = azurerm_network_security_group.frontend.id
}

resource "azurerm_subnet_network_security_group_association" "backend" {
  subnet_id                 = azurerm_subnet.backend.id
  network_security_group_id = azurerm_network_security_group.backend.id
}

# Route Table for Spoke (routes traffic through hub firewall)
resource "azurerm_route_table" "spoke" {
  name                = "${local.naming_prefix}-spoke-rt"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name

  route {
    name                   = "DefaultRoute"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = azurerm_firewall.main.ip_configuration[0].private_ip_address
  }

  tags = local.common_tags
}

# Associate Route Table with Frontend Subnet
resource "azurerm_subnet_route_table_association" "frontend" {
  subnet_id      = azurerm_subnet.frontend.id
  route_table_id = azurerm_route_table.spoke.id
}

# Associate Route Table with Backend Subnet
resource "azurerm_subnet_route_table_association" "backend" {
  subnet_id      = azurerm_subnet.backend.id
  route_table_id = azurerm_route_table.spoke.id
}

# VNet Peering from Spoke to Hub
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                      = "${local.naming_prefix}-spoke-to-hub-peer"
  resource_group_name       = azurerm_resource_group.application.name
  virtual_network_name      = azurerm_virtual_network.spoke.name
  remote_virtual_network_id = azurerm_virtual_network.hub.id
  allow_forwarded_traffic   = true
  allow_gateway_transit     = false
  use_remote_gateways       = false
}

# VNet Peering from Hub to Spoke
resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  name                      = "${local.naming_prefix}-hub-to-spoke-peer"
  resource_group_name       = azurerm_resource_group.platform.name
  virtual_network_name      = azurerm_virtual_network.hub.name
  remote_virtual_network_id = azurerm_virtual_network.spoke.id
  allow_forwarded_traffic   = true
  allow_gateway_transit     = true
  use_remote_gateways       = false
}