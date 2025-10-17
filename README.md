# Azure Landing Zone with Terraform

This Terraform configuration implements a comprehensive Azure landing zone architecture following Azure best practices. It creates a hub-and-spoke network topology with security, monitoring, and workload resources.

## Architecture Overview

The implementation creates two main components:

### 1. Platform Landing Zone (Hub)
- **Hub Virtual Network** with Azure Firewall, Bastion, and Gateway subnets
- **Azure Firewall** for centralized network security and routing
- **Azure Bastion** for secure RDP/SSH access to VMs
- **DDoS Protection** for network-level protection
- **Network Watcher** for network monitoring

### 2. Application Landing Zone (Spoke)
- **Spoke Virtual Network** peered with the hub
- **Application Gateway** with Web Application Firewall (WAF)
- **VM Scale Sets** for frontend and backend tiers across availability zones
- **Internal Load Balancer** for backend traffic distribution
- **Azure Key Vault** with private endpoint for secrets management
- **Comprehensive monitoring** with Log Analytics and Application Insights

## Features

### High Availability & Resilience
- ✅ Zone-redundant deployment across 3 availability zones
- ✅ Auto-scaling VM Scale Sets with health probes
- ✅ Zone-redundant Application Gateway and Load Balancer
- ✅ Automatic instance repair for unhealthy VMs

### Security
- ✅ Hub-and-spoke network architecture with centralized firewall
- ✅ Network Security Groups with least-privilege access
- ✅ Private endpoints for Key Vault access
- ✅ WAF protection on Application Gateway
- ✅ Microsoft Defender for Cloud integration
- ✅ Secure secrets management with Key Vault

### Monitoring & Observability
- ✅ Centralized logging with Log Analytics workspace
- ✅ Application performance monitoring with Application Insights
- ✅ Comprehensive diagnostic settings for all resources
- ✅ Data collection rules for VM monitoring

### Best Practices
- ✅ Consistent resource naming and tagging
- ✅ Infrastructure as Code with Terraform
- ✅ Modular and maintainable code structure
- ✅ Secure password generation and storage

## Prerequisites

- Azure CLI installed and authenticated
- Terraform >= 1.0 installed
- Appropriate Azure permissions to create resources
- An Azure subscription

## Quick Start

1. **Clone and Setup**
   ```bash
   # Copy the example variables file
   cp terraform.tfvars.example terraform.tfvars

   # Edit terraform.tfvars with your specific values
   nano terraform.tfvars
   ```

2. **Deploy Infrastructure**
   ```bash
   # Initialize Terraform
   terraform init

   # Review the plan
   terraform plan

   # Deploy the infrastructure
   terraform apply
   ```

3. **Access Your Application**
   ```bash
   # Get the Application Gateway public IP
   terraform output application_gateway_public_ip

   # Access the application in your browser
   # http://<application_gateway_public_ip>
   ```

## Configuration

### Required Variables

Edit `terraform.tfvars` to customize your deployment:

```hcl
# Project Configuration
project_name = "your-project-name"
environment  = "prod"  # or "dev", "staging"

# Network Configuration
primary_region = "East US 2"  # Your preferred Azure region

# Security Configuration
allowed_ip_ranges = ["your.public.ip/32"]  # Your IP ranges
```

### Network Architecture

The implementation uses the following network design:

**Hub VNet (10.0.0.0/16):**
- Azure Firewall Subnet: 10.0.1.0/26
- Azure Bastion Subnet: 10.0.2.0/27
- Gateway Subnet: 10.0.3.0/27

**Spoke VNet (10.1.0.0/16):**
- Application Gateway Subnet: 10.1.3.0/24
- Frontend Subnet: 10.1.1.0/24
- Backend Subnet: 10.1.2.0/24
- Private Endpoints Subnet: 10.1.4.0/24

## Resource Groups Created

- `{project-name}-{environment}-platform-rg` - Hub networking and shared services
- `{project-name}-{environment}-application-rg` - Application workload resources

## Key Resources

### Platform Landing Zone
- Azure Firewall with network rules
- Azure Bastion for secure VM access
- Hub Virtual Network with subnets
- DDoS Protection Plan (optional)
- Network Watcher

### Application Landing Zone
- Application Gateway with WAF
- VM Scale Sets (Frontend and Backend)
- Internal Load Balancer
- Azure Key Vault with Private Endpoint
- Log Analytics Workspace
- Application Insights

## Security Considerations

### Network Security
- All internet traffic routes through Azure Firewall
- Network Security Groups restrict traffic between subnets
- Private endpoints used for Key Vault access
- WAF protects against common web vulnerabilities

### Identity & Access
- Service principals used for Terraform deployment
- Key Vault access policies restrict secret access
- VM passwords stored securely in Key Vault

### Monitoring
- All resources configured with diagnostic settings
- Security alerts enabled through Microsoft Defender
- Activity logs captured in Log Analytics

## Operations

### Scaling
The VM Scale Sets automatically scale based on CPU utilization:
- Scale out when CPU > 75% for 5 minutes
- Scale in when CPU < 25% for 5 minutes
- Min instances: 2, Max instances: 10

### Monitoring
Access monitoring through:
- Azure Portal > Log Analytics Workspace
- Application Insights for application performance
- Azure Monitor for infrastructure metrics

### Backup & Recovery
Consider implementing:
- Azure Backup for VM Scale Sets
- Geo-redundant storage for critical data
- Disaster recovery planning

## Cost Optimization

### Development Environment
For dev/test environments, consider:
```hcl
# Smaller VM sizes
frontend_vm_size = "Standard_B1s"
backend_vm_size  = "Standard_B1s"

# Disable DDoS protection
enable_ddos_protection = false

# Reduce instance counts
frontend_instance_count = 1
backend_instance_count  = 1
```

### Production Environment
For production, consider:
- Reserved instances for predictable workloads
- Spot instances for non-critical workloads
- Azure Hybrid Benefit for Windows Server/SQL Server

## Troubleshooting

### Common Issues

1. **Key Vault naming conflicts**
   - Key Vault names must be globally unique
   - The configuration includes a random suffix

2. **Subnet size limitations**
   - Azure Firewall subnet must be /26 or larger
   - Azure Bastion subnet must be /27 or larger

3. **VM Scale Set deployment failures**
   - Check VM size availability in your region
   - Verify quota limits for your subscription

### Debugging Commands

```bash
# Check Terraform state
terraform state list

# View specific resource
terraform state show azurerm_application_gateway.main

# Import existing resource if needed
terraform import azurerm_resource_group.example /subscriptions/xxx/resourceGroups/example
```

## Cleanup

To destroy all resources:

```bash
terraform destroy
```

**Warning**: This will permanently delete all resources. Ensure you have backups of any important data.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

For questions and support:
- Review Azure documentation for specific service issues
- Check Terraform documentation for configuration questions
- Submit issues for bugs or feature requests

## References

- [Azure Landing Zone Architecture](https://docs.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/)
- [Azure Well-Architected Framework](https://docs.microsoft.com/en-us/azure/architecture/framework/)
- [Terraform Azure Provider Documentation](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)