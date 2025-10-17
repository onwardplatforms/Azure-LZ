# ===================================================================
# WORKLOAD INFRASTRUCTURE - APPLICATION GATEWAY, LOAD BALANCER, VM SCALE SETS
# ===================================================================

# Random password for VM admin (if not provided via variable)
resource "random_password" "vm_admin" {
  count   = var.vm_admin_password == null ? 1 : 0
  length  = 16
  special = true
}

# Public IP for Application Gateway
resource "azurerm_public_ip" "appgw" {
  name                = "${local.naming_prefix}-appgw-pip"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.availability_zones
  tags                = local.common_tags
}

# Application Gateway
resource "azurerm_application_gateway" "main" {
  name                = "${local.naming_prefix}-appgw"
  resource_group_name = azurerm_resource_group.application.name
  location            = azurerm_resource_group.application.location
  zones               = local.availability_zones

  sku {
    name     = "WAF_v2"
    tier     = "WAF_v2"
    capacity = 2
  }

  gateway_ip_configuration {
    name      = "appGatewayIpConfig"
    subnet_id = azurerm_subnet.appgw.id
  }

  frontend_port {
    name = "httpPort"
    port = 80
  }

  frontend_port {
    name = "httpsPort"
    port = 443
  }

  frontend_ip_configuration {
    name                 = "appGatewayFrontendIP"
    public_ip_address_id = azurerm_public_ip.appgw.id
  }

  backend_address_pool {
    name = "appGatewayBackendPool"
  }

  backend_http_settings {
    name                  = "appGatewayBackendHttpSettings"
    cookie_based_affinity = "Disabled"
    port                  = 80
    protocol              = "Http"
    request_timeout       = 60
  }

  http_listener {
    name                           = "appGatewayHttpListener"
    frontend_ip_configuration_name = "appGatewayFrontendIP"
    frontend_port_name             = "httpPort"
    protocol                       = "Http"
  }

  request_routing_rule {
    name                       = "appGatewayRoutingRule"
    rule_type                  = "Basic"
    http_listener_name         = "appGatewayHttpListener"
    backend_address_pool_name  = "appGatewayBackendPool"
    backend_http_settings_name = "appGatewayBackendHttpSettings"
    priority                   = 100
  }

  waf_configuration {
    enabled          = true
    firewall_mode    = "Prevention"
    rule_set_type    = "OWASP"
    rule_set_version = "3.2"
  }

  tags = local.common_tags
}

# Internal Load Balancer for backend communication
resource "azurerm_lb" "internal" {
  name                = "${local.naming_prefix}-internal-lb"
  location            = azurerm_resource_group.application.location
  resource_group_name = azurerm_resource_group.application.name
  sku                 = "Standard"
  sku_tier            = "Regional"

  frontend_ip_configuration {
    name                          = "internal-lb-frontend"
    subnet_id                     = azurerm_subnet.backend.id
    private_ip_address_allocation = "Dynamic"
    zones                         = local.availability_zones
  }

  tags = local.common_tags
}

# Load Balancer Backend Pool
resource "azurerm_lb_backend_address_pool" "internal" {
  loadbalancer_id = azurerm_lb.internal.id
  name            = "internal-lb-backend-pool"
}

# Load Balancer Health Probe
resource "azurerm_lb_probe" "internal" {
  loadbalancer_id = azurerm_lb.internal.id
  name            = "http-probe"
  port            = 80
  protocol        = "Http"
  request_path    = "/"
}

# Load Balancer Rule
resource "azurerm_lb_rule" "internal" {
  loadbalancer_id                = azurerm_lb.internal.id
  name                           = "http-rule"
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = "internal-lb-frontend"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.internal.id]
  probe_id                       = azurerm_lb_probe.internal.id
}

# Frontend VM Scale Set
resource "azurerm_linux_virtual_machine_scale_set" "frontend" {
  name                = "${local.naming_prefix}-frontend-vmss"
  resource_group_name = azurerm_resource_group.application.name
  location            = azurerm_resource_group.application.location
  sku                 = var.frontend_vm_size
  instances           = var.frontend_instance_count
  zones               = local.availability_zones
  zone_balance        = true

  admin_username                  = var.vm_admin_username
  admin_password                  = coalesce(var.vm_admin_password, try(random_password.vm_admin[0].result, "TempPass123!"))
  disable_password_authentication = false

  upgrade_mode = "Automatic"

  automatic_instance_repair {
    enabled      = true
    grace_period = "PT30M"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    storage_account_type = "Premium_LRS"
    caching              = "ReadWrite"
  }

  network_interface {
    name    = "frontend-nic"
    primary = true

    ip_configuration {
      name      = "internal"
      primary   = true
      subnet_id = azurerm_subnet.frontend.id
      application_gateway_backend_address_pool_ids = [
        tolist(azurerm_application_gateway.main.backend_address_pool)[0].id
      ]
    }
  }

  custom_data = base64encode(templatefile("${path.module}/scripts/frontend-init.sh", {
    vm_type = "frontend"
  }))

  tags = local.common_tags
}

# Backend VM Scale Set
resource "azurerm_linux_virtual_machine_scale_set" "backend" {
  name                = "${local.naming_prefix}-backend-vmss"
  resource_group_name = azurerm_resource_group.application.name
  location            = azurerm_resource_group.application.location
  sku                 = var.backend_vm_size
  instances           = var.backend_instance_count
  zones               = local.availability_zones
  zone_balance        = true

  admin_username                  = var.vm_admin_username
  admin_password                  = coalesce(var.vm_admin_password, try(random_password.vm_admin[0].result, "TempPass123!"))
  disable_password_authentication = false

  upgrade_mode = "Automatic"

  automatic_instance_repair {
    enabled      = true
    grace_period = "PT30M"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    storage_account_type = "Premium_LRS"
    caching              = "ReadWrite"
  }

  network_interface {
    name    = "backend-nic"
    primary = true

    ip_configuration {
      name      = "internal"
      primary   = true
      subnet_id = azurerm_subnet.backend.id
      load_balancer_backend_address_pool_ids = [
        azurerm_lb_backend_address_pool.internal.id
      ]
    }
  }

  custom_data = base64encode(templatefile("${path.module}/scripts/backend-init.sh", {
    vm_type = "backend"
  }))

  tags = local.common_tags
}

# Autoscale Setting for Frontend Scale Set
resource "azurerm_monitor_autoscale_setting" "frontend" {
  name                = "${local.naming_prefix}-frontend-autoscale"
  resource_group_name = azurerm_resource_group.application.name
  location            = azurerm_resource_group.application.location
  target_resource_id  = azurerm_linux_virtual_machine_scale_set.frontend.id

  profile {
    name = "defaultProfile"

    capacity {
      default = var.frontend_instance_count
      minimum = 2
      maximum = 10
    }

    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.frontend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "GreaterThan"
        threshold          = 75
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT1M"
      }
    }

    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.frontend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = 25
      }

      scale_action {
        direction = "Decrease"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }
  }

  tags = local.common_tags
}

# Autoscale Setting for Backend Scale Set
resource "azurerm_monitor_autoscale_setting" "backend" {
  name                = "${local.naming_prefix}-backend-autoscale"
  resource_group_name = azurerm_resource_group.application.name
  location            = azurerm_resource_group.application.location
  target_resource_id  = azurerm_linux_virtual_machine_scale_set.backend.id

  profile {
    name = "defaultProfile"

    capacity {
      default = var.backend_instance_count
      minimum = 2
      maximum = 10
    }

    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.backend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "GreaterThan"
        threshold          = 75
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT1M"
      }
    }

    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.backend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = 25
      }

      scale_action {
        direction = "Decrease"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }
  }

  tags = local.common_tags
}