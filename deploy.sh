#!/bin/bash

# Azure Landing Zone Deployment Script
# This script helps deploy the Azure landing zone infrastructure

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."

    # Check if Azure CLI is installed
    if ! command -v az &> /dev/null; then
        print_error "Azure CLI is not installed. Please install it first."
        exit 1
    fi

    # Check if Terraform is installed
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install it first."
        exit 1
    fi

    # Check if logged into Azure
    if ! az account show &> /dev/null; then
        print_error "Not logged into Azure. Please run 'az login' first."
        exit 1
    fi

    print_success "Prerequisites check passed!"
}

# Setup configuration
setup_config() {
    print_status "Setting up configuration..."

    if [ ! -f "terraform.tfvars" ]; then
        if [ -f "terraform.tfvars.example" ]; then
            cp terraform.tfvars.example terraform.tfvars
            print_warning "Created terraform.tfvars from example file."
            print_warning "Please edit terraform.tfvars with your specific values before proceeding."
            read -p "Press Enter to continue after editing terraform.tfvars..."
        else
            print_error "terraform.tfvars.example not found!"
            exit 1
        fi
    else
        print_success "terraform.tfvars already exists."
    fi
}

# Initialize Terraform
init_terraform() {
    print_status "Initializing Terraform..."
    terraform init
    print_success "Terraform initialized successfully!"
}

# Plan deployment
plan_deployment() {
    print_status "Planning deployment..."
    terraform plan -out=tfplan
    print_success "Deployment plan created!"

    print_warning "Please review the plan above carefully."
    read -p "Do you want to proceed with the deployment? (y/N): " -r
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_status "Deployment cancelled."
        exit 0
    fi
}

# Apply deployment
apply_deployment() {
    print_status "Applying deployment..."
    terraform apply tfplan
    print_success "Deployment completed successfully!"
}

# Show outputs
show_outputs() {
    print_status "Deployment outputs:"
    echo "=================================="
    terraform output
    echo "=================================="

    # Get Application Gateway IP
    APP_GW_IP=$(terraform output -raw application_gateway_public_ip 2>/dev/null || echo "Not available")
    if [ "$APP_GW_IP" != "Not available" ]; then
        print_success "Application is accessible at: http://$APP_GW_IP"
    fi
}

# Main deployment function
deploy() {
    print_status "Starting Azure Landing Zone deployment..."
    echo "========================================"

    check_prerequisites
    setup_config
    init_terraform
    plan_deployment
    apply_deployment
    show_outputs

    print_success "Azure Landing Zone deployed successfully!"
    print_status "Next steps:"
    echo "  1. Access your application using the URL shown above"
    echo "  2. Configure monitoring and alerting in Azure Portal"
    echo "  3. Set up backup and disaster recovery procedures"
    echo "  4. Review security settings and compliance"
}

# Destroy function
destroy() {
    print_warning "This will destroy ALL resources created by this Terraform configuration!"
    print_warning "This action cannot be undone!"
    read -p "Are you absolutely sure you want to destroy all resources? (y/N): " -r

    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_status "Destroy cancelled."
        exit 0
    fi

    print_warning "Last chance! Type 'destroy' to confirm:"
    read -p "> " confirm

    if [ "$confirm" = "destroy" ]; then
        print_status "Destroying resources..."
        terraform destroy -auto-approve
        print_success "Resources destroyed successfully!"
    else
        print_status "Destroy cancelled."
    fi
}

# Help function
show_help() {
    echo "Azure Landing Zone Deployment Script"
    echo "Usage: $0 [COMMAND]"
    echo ""
    echo "Commands:"
    echo "  deploy    Deploy the Azure landing zone (default)"
    echo "  plan      Show deployment plan without applying"
    echo "  destroy   Destroy all resources"
    echo "  output    Show deployment outputs"
    echo "  help      Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0            # Deploy the landing zone"
    echo "  $0 deploy     # Deploy the landing zone"
    echo "  $0 plan       # Show what will be deployed"
    echo "  $0 destroy    # Destroy all resources"
}

# Main script logic
case "${1:-deploy}" in
    "deploy")
        deploy
        ;;
    "plan")
        check_prerequisites
        setup_config
        init_terraform
        terraform plan
        ;;
    "destroy")
        check_prerequisites
        destroy
        ;;
    "output")
        terraform output
        ;;
    "help"|"-h"|"--help")
        show_help
        ;;
    *)
        print_error "Unknown command: $1"
        show_help
        exit 1
        ;;
esac