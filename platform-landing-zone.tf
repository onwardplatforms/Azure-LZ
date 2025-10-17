# ===================================================================
# PLATFORM LANDING ZONE - HUB NETWORKING AND SHARED SERVICES
# ===================================================================

# Resource Group for Platform Landing Zone
resource "azurerm_resource_group" "platform" {
  name     = "${local.naming_prefix}-platform-rg"
  location = local.primary_region
  tags     = local.common_tags
}

# DDoS Protection Plan
resource "azurerm_network_ddos_protection_plan" "main" {
  count               = var.enable_ddos_protection ? 1 : 0
  name                = "${local.naming_prefix}-ddos-plan"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  tags                = local.common_tags
}

# Hub Virtual Network
resource "azurerm_virtual_network" "hub" {
  name                = "${local.naming_prefix}-hub-vnet"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  address_space       = [local.hub_vnet_cidr]
  dns_servers         = ["168.63.129.16"] # Azure DNS

  dynamic "ddos_protection_plan" {
    for_each = var.enable_ddos_protection ? [1] : []
    content {
      id     = azurerm_network_ddos_protection_plan.main[0].id
      enable = true
    }
  }

  tags = local.common_tags
}

# Azure Firewall Subnet (must be named "AzureFirewallSubnet")
resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.platform.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.hub_firewall_subnet_cidr]
}

# Azure Bastion Subnet (must be named "AzureBastionSubnet")
resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.platform.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.hub_bastion_subnet_cidr]
}

# Gateway Subnet for VPN/ExpressRoute
resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.platform.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [local.hub_gateway_subnet_cidr]
}

# Public IP for Azure Firewall
resource "azurerm_public_ip" "firewall" {
  name                = "${local.naming_prefix}-fw-pip"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.availability_zones
  tags                = local.common_tags
}

# Azure Firewall
resource "azurerm_firewall" "main" {
  name                = "${local.naming_prefix}-fw"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  zones               = local.availability_zones

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }

  tags = local.common_tags
}

# Azure Firewall Network Rules
resource "azurerm_firewall_network_rule_collection" "main" {
  name                = "AllowOutbound"
  azure_firewall_name = azurerm_firewall.main.name
  resource_group_name = azurerm_resource_group.platform.name
  priority            = 100
  action              = "Allow"

  rule {
    name = "AllowHTTPSOutbound"
    source_addresses = [
      local.spoke_vnet_cidr,
    ]
    destination_ports = [
      "443",
      "80",
    ]
    destination_addresses = ["*"]
    protocols = [
      "TCP",
    ]
  }

  rule {
    name = "AllowDNS"
    source_addresses = [
      local.spoke_vnet_cidr,
    ]
    destination_ports = [
      "53",
    ]
    destination_addresses = ["*"]
    protocols = [
      "UDP",
    ]
  }
}

# Public IP for Azure Bastion
resource "azurerm_public_ip" "bastion" {
  name                = "${local.naming_prefix}-bastion-pip"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.availability_zones
  tags                = local.common_tags
}

# Azure Bastion
resource "azurerm_bastion_host" "main" {
  name                = "${local.naming_prefix}-bastion"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  sku                 = "Standard"

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion.id
  }

  tags = local.common_tags
}

# Route Table for Hub (routes traffic through firewall)
resource "azurerm_route_table" "hub" {
  name                = "${local.naming_prefix}-hub-rt"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  tags                = local.common_tags
}

# Network Watcher (required for platform monitoring)
resource "azurerm_network_watcher" "main" {
  name                = "${local.naming_prefix}-nw"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  tags                = local.common_tags
}