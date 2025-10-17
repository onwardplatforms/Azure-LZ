# ===================================================================
# MONITORING, SECURITY, AND KEY VAULT COMPONENTS
# ===================================================================

# Log Analytics Workspace for centralized logging
resource "azurerm_log_analytics_workspace" "main" {
  name                = "${local.naming_prefix}-law"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days
  tags                = local.common_tags
}

# Application Insights for application monitoring
resource "azurerm_application_insights" "main" {
  name                = "${local.naming_prefix}-appinsights"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = local.common_tags
}

# Data Collection Rule for VM monitoring
resource "azurerm_monitor_data_collection_rule" "vm_monitoring" {
  name                = "${local.naming_prefix}-dcr-vm"
  resource_group_name = azurerm_resource_group.application.name
  location            = azurerm_resource_group.application.location

  destinations {
    log_analytics {
      workspace_resource_id = azurerm_log_analytics_workspace.main.id
      name                  = "destination-law"
    }
  }

  data_flow {
    streams      = ["Microsoft-Perf", "Microsoft-Syslog", "Microsoft-WindowsEvent"]
    destinations = ["destination-law"]
  }

  data_sources {
    performance_counter {
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60
      counter_specifiers = [
        "\\Processor Information(_Total)\\% Processor Time",
        "\\Processor Information(_Total)\\% Privileged Time",
        "\\Processor Information(_Total)\\% User Time",
        "\\Memory\\Available Bytes",
        "\\Memory\\% Committed Bytes In Use",
        "\\LogicalDisk(_Total)\\% Disk Time",
        "\\LogicalDisk(_Total)\\% Disk Read Time",
        "\\LogicalDisk(_Total)\\% Disk Write Time",
        "\\LogicalDisk(_Total)\\% Free Space",
        "\\Network Interface(*)\\Bytes Total/sec"
      ]
      name = "perfCounterDataSource"
    }

    syslog {
      facility_names = [
        "auth",
        "authpriv",
        "daemon",
        "kern",
        "syslog"
      ]
      log_levels = [
        "Debug",
        "Info",
        "Notice",
        "Warning",
        "Error",
        "Critical",
        "Alert",
        "Emergency"
      ]
      name    = "syslogDataSource"
      streams = ["Microsoft-Syslog"]
    }
  }

  tags = local.common_tags
}

# Current client configuration for Key Vault access
data "azurerm_client_config" "current" {}

# Azure Key Vault for secrets management (zone resilient)
resource "azurerm_key_vault" "main" {
  name                        = "${local.naming_prefix}-kv-${random_id.kv_suffix.hex}"
  location                    = azurerm_resource_group.application.location
  resource_group_name         = azurerm_resource_group.application.name
  enabled_for_disk_encryption = true
  tenant_id                   = data.azurerm_client_config.current.tenant_id
  soft_delete_retention_days  = 7
  purge_protection_enabled    = false
  sku_name                    = "standard"

  # Enable for deployment and template deployment
  enabled_for_deployment          = true
  enabled_for_template_deployment = true

  # Network access rules
  network_acls {
    bypass         = "AzureServices"
    default_action = "Deny"

    # Allow access from spoke VNet
    virtual_network_subnet_ids = [
      azurerm_subnet.frontend.id,
      azurerm_subnet.backend.id,
      azurerm_subnet.private_endpoints.id
    ]
  }

  tags = local.common_tags
}

# Random suffix for Key Vault name (must be globally unique)
resource "random_id" "kv_suffix" {
  byte_length = 4
}

# Key Vault Access Policy for current user/service principal
resource "azurerm_key_vault_access_policy" "current" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  key_permissions = [
    "Get", "List", "Create", "Delete", "Update", "Recover", "Purge"
  ]

  secret_permissions = [
    "Get", "List", "Set", "Delete", "Recover", "Purge"
  ]

  certificate_permissions = [
    "Get", "List", "Create", "Delete", "Update", "Import", "Recover", "Purge"
  ]
}

# Store VM admin password in Key Vault
resource "azurerm_key_vault_secret" "vm_admin_password" {
  count        = length(random_password.vm_admin) > 0 ? 1 : 0
  name         = "vm-admin-password"
  value        = try(random_password.vm_admin[0].result, "default-value")
  key_vault_id = azurerm_key_vault.main.id
  depends_on   = [azurerm_key_vault_access_policy.current]
  tags         = local.common_tags
}

# Private Endpoint for Key Vault
resource "azurerm_private_endpoint" "keyvault" {
  name                = "${local.naming_prefix}-kv-pe"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "${local.naming_prefix}-kv-psc"
    private_connection_resource_id = azurerm_key_vault.main.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.keyvault.id]
  }

  tags = local.common_tags
}

# Private DNS Zone for Key Vault
resource "azurerm_private_dns_zone" "keyvault" {
  name                = "privatelink.vaultcore.azure.net"
  resource_group_name = azurerm_resource_group.application.name
  tags                = local.common_tags
}

# Link Private DNS Zone to Spoke VNet
resource "azurerm_private_dns_zone_virtual_network_link" "keyvault_spoke" {
  name                  = "${local.naming_prefix}-kv-dns-link"
  resource_group_name   = azurerm_resource_group.application.name
  private_dns_zone_name = azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = azurerm_virtual_network.spoke.id
  tags                  = local.common_tags
}

# Security Center (Microsoft Defender for Cloud) configuration
resource "azurerm_security_center_subscription_pricing" "main" {
  tier          = "Standard"
  resource_type = "VirtualMachines"
}

resource "azurerm_security_center_subscription_pricing" "storage" {
  tier          = "Standard"
  resource_type = "StorageAccounts"
}

resource "azurerm_security_center_subscription_pricing" "keyvaults" {
  tier          = "Standard"
  resource_type = "KeyVaults"
}

# Activity Log Diagnostics
resource "azurerm_monitor_diagnostic_setting" "subscription" {
  name                       = "${local.naming_prefix}-activity-log"
  target_resource_id         = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "Administrative"
  }

  enabled_log {
    category = "Security"
  }

  enabled_log {
    category = "ServiceHealth"
  }

  enabled_log {
    category = "Alert"
  }

  enabled_log {
    category = "Recommendation"
  }

  enabled_log {
    category = "Policy"
  }

  enabled_log {
    category = "Autoscale"
  }

  enabled_log {
    category = "ResourceHealth"
  }
}

# Application Gateway Diagnostics
resource "azurerm_monitor_diagnostic_setting" "appgw" {
  name                       = "${local.naming_prefix}-appgw-diag"
  target_resource_id         = azurerm_application_gateway.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "ApplicationGatewayAccessLog"
  }

  enabled_log {
    category = "ApplicationGatewayPerformanceLog"
  }

  enabled_log {
    category = "ApplicationGatewayFirewallLog"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Load Balancer Diagnostics
resource "azurerm_monitor_diagnostic_setting" "lb" {
  name                       = "${local.naming_prefix}-lb-diag"
  target_resource_id         = azurerm_lb.internal.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "LoadBalancerAlertEvent"
  }

  enabled_log {
    category = "LoadBalancerProbeHealthStatus"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Key Vault Diagnostics
resource "azurerm_monitor_diagnostic_setting" "keyvault" {
  name                       = "${local.naming_prefix}-kv-diag"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "AuditEvent"
  }

  enabled_log {
    category = "AzurePolicyEvaluationDetails"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Virtual Network Diagnostics
resource "azurerm_monitor_diagnostic_setting" "spoke_vnet" {
  name                       = "${local.naming_prefix}-spoke-vnet-diag"
  target_resource_id         = azurerm_virtual_network.spoke.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "VMProtectionAlerts"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Network Security Group Diagnostics
resource "azurerm_monitor_diagnostic_setting" "frontend_nsg" {
  name                       = "${local.naming_prefix}-frontend-nsg-diag"
  target_resource_id         = azurerm_network_security_group.frontend.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}

resource "azurerm_monitor_diagnostic_setting" "backend_nsg" {
  name                       = "${local.naming_prefix}-backend-nsg-diag"
  target_resource_id         = azurerm_network_security_group.backend.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}