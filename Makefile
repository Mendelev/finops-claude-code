# ================================================================
# FinOps - Cloud Cost Management Platform
# Makefile for Infrastructure Bootstrap and Job Management
# ================================================================
#
# Prerequisites:
# - Copy .env.example to .env and configure all variables
# - Install: Azure CLI, AWS CLI, Docker, Docker Compose, psql, mongosh
# - Login: az login && aws configure
#
# Usage:
#   make help              # Show available targets
#   make check             # Validate environment and dependencies
#   make azure-bootstrap   # Create Azure infrastructure
#   make aws-bootstrap     # Create AWS IAM user and policies
#   make db-apply          # Apply database schemas
#   make jobs-local        # Run jobs locally via Docker Compose
#   make deploy-containerapps # Deploy jobs to Azure Container Apps
#   make clean             # Clean local resources
#   make verify-all        # Verify all components are working
#
# ================================================================

.DEFAULT_GOAL := help
.PHONY: help check azure-bootstrap aws-bootstrap db-apply jobs-local deploy-containerapps clean verify-all

# Color codes for output
RED := \033[0;31m
GREEN := \033[0;32m
YELLOW := \033[0;33m
BLUE := \033[0;34m
PURPLE := \033[0;35m
CYAN := \033[0;36m
NC := \033[0m # No Color

# Log prefixes
LOG_OK := $(GREEN)[OK]$(NC)
LOG_ERR := $(RED)[ERR]$(NC)
LOG_INFO := $(BLUE)[INFO]$(NC)
LOG_WARN := $(YELLOW)[WARN]$(NC)

# Environment file check
ENV_FILE := .env
ifeq (,$(wildcard $(ENV_FILE)))
    $(error $(LOG_ERR) .env file not found. Copy .env.example to .env and configure it)
endif

# Load environment variables
include $(ENV_FILE)
export

# ================================================================
# HELP AND VALIDATION
# ================================================================

help: ## Show this help message
	@echo "$(CYAN)FinOps - Cloud Cost Management Platform$(NC)"
	@echo "$(CYAN)=========================================$(NC)"
	@echo ""
	@echo "$(YELLOW)Available targets:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  $(GREEN)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(YELLOW)Typical workflow:$(NC)"
	@echo "  1. $(PURPLE)make check$(NC)              # Validate environment"
	@echo "  2. $(PURPLE)make azure-bootstrap$(NC)   # Create Azure resources"
	@echo "  3. $(PURPLE)make aws-bootstrap$(NC)     # Create AWS resources"
	@echo "  4. $(PURPLE)make db-apply$(NC)          # Setup databases"
	@echo "  5. $(PURPLE)make jobs-local$(NC)        # Test jobs locally"
	@echo "  6. $(PURPLE)make deploy-containerapps$(NC) # Deploy to production"
	@echo ""

check: ## Validate environment and dependencies
	@echo "$(LOG_INFO) Checking environment and dependencies..."
	@echo "$(LOG_INFO) Validating .env file..."
	@test -f .env || (echo "$(LOG_ERR) .env file not found" && exit 1)
	@test -n "$(AZURE_SUBSCRIPTION_ID)" || (echo "$(LOG_ERR) AZURE_SUBSCRIPTION_ID not set" && exit 1)
	@test -n "$(AWS_ACCESS_KEY_ID)" || (echo "$(LOG_ERR) AWS_ACCESS_KEY_ID not set" && exit 1)
	@test -n "$(POSTGRES_DSN)" || (echo "$(LOG_ERR) POSTGRES_DSN not set" && exit 1)
	@test -n "$(MONGO_URI)" || (echo "$(LOG_ERR) MONGO_URI not set" && exit 1)
	@echo "$(LOG_OK) Environment variables validated"
	
	@echo "$(LOG_INFO) Checking CLI tools..."
	@command -v az >/dev/null 2>&1 || (echo "$(LOG_ERR) Azure CLI not installed" && exit 1)
	@command -v aws >/dev/null 2>&1 || (echo "$(LOG_ERR) AWS CLI not installed" && exit 1)
	@command -v docker >/dev/null 2>&1 || (echo "$(LOG_ERR) Docker not installed" && exit 1)
	@command -v docker-compose >/dev/null 2>&1 || (echo "$(LOG_ERR) Docker Compose not installed" && exit 1)
	@command -v psql >/dev/null 2>&1 || (echo "$(LOG_ERR) PostgreSQL client (psql) not installed" && exit 1)
	@command -v mongosh >/dev/null 2>&1 || (echo "$(LOG_ERR) MongoDB client (mongosh) not installed" && exit 1)
	@echo "$(LOG_OK) All required CLI tools found"
	
	@echo "$(LOG_INFO) Checking Azure login..."
	@az account show >/dev/null 2>&1 || (echo "$(LOG_ERR) Not logged in to Azure. Run: az login" && exit 1)
	@echo "$(LOG_OK) Azure authentication verified"
	
	@echo "$(LOG_INFO) Checking AWS configuration..."
	@aws sts get-caller-identity >/dev/null 2>&1 || (echo "$(LOG_ERR) AWS not configured. Run: aws configure" && exit 1)
	@echo "$(LOG_OK) AWS authentication verified"
	
	@echo "$(LOG_OK) All prerequisites satisfied"

# ================================================================
# INFRASTRUCTURE BOOTSTRAP
# ================================================================

azure-bootstrap: check ## Create Azure infrastructure (Resource Group, Storage, Key Vault, App Registration)
	@echo "$(LOG_INFO) Starting Azure infrastructure bootstrap..."
	@echo "$(LOG_INFO) Target subscription: $(AZURE_SUBSCRIPTION_ID)"
	@echo "$(LOG_INFO) Resource Group: $(AZURE_RESOURCE_GROUP)"
	@echo "$(LOG_INFO) Location: $(AZURE_LOCATION)"
	
	@echo "$(LOG_INFO) Setting Azure subscription context..."
	@az account set --subscription $(AZURE_SUBSCRIPTION_ID) || (echo "$(LOG_ERR) Failed to set subscription" && exit 1)
	
	@echo "$(LOG_INFO) Creating Resource Group..."
	@az group create \
		--name $(AZURE_RESOURCE_GROUP) \
		--location "$(AZURE_LOCATION)" \
		--output none || (echo "$(LOG_ERR) Failed to create resource group" && exit 1)
	@echo "$(LOG_OK) Resource Group created: $(AZURE_RESOURCE_GROUP)"
	
	@echo "$(LOG_INFO) Creating Storage Account..."
	@chmod +x infra/azure/storage.sh
	@./infra/azure/storage.sh || (echo "$(LOG_ERR) Failed to create storage resources" && exit 1)
	@echo "$(LOG_OK) Storage Account and containers created"
	
	@echo "$(LOG_INFO) Creating App Registration..."
	@chmod +x infra/azure/appreg.sh
	@./infra/azure/appreg.sh || (echo "$(LOG_ERR) Failed to create app registration" && exit 1)
	@echo "$(LOG_OK) App Registration created"
	
	@echo "$(LOG_INFO) Creating Key Vault..."
	@chmod +x infra/azure/keyvault.sh
	@./infra/azure/keyvault.sh || (echo "$(LOG_ERR) Failed to create key vault" && exit 1)
	@echo "$(LOG_OK) Key Vault created and secrets stored"
	
	@echo "$(LOG_OK) Azure infrastructure bootstrap completed successfully"
	@echo "$(LOG_INFO) Verification commands:"
	@echo "  az group show --name $(AZURE_RESOURCE_GROUP)"
	@echo "  az storage account show --name $(AZURE_STORAGE_ACCOUNT) --resource-group $(AZURE_RESOURCE_GROUP)"
	@echo "  az keyvault show --name $(AZURE_KEYVAULT_NAME)"

aws-bootstrap: check ## Create AWS IAM user with Pricing API access
	@echo "$(LOG_INFO) Starting AWS infrastructure bootstrap..."
	@echo "$(LOG_INFO) Creating IAM user: $(AWS_IAM_USER_NAME)"
	
	@chmod +x infra/aws/iam_user.sh
	@./infra/aws/iam_user.sh || (echo "$(LOG_ERR) Failed to create AWS IAM user" && exit 1)
	
	@echo "$(LOG_OK) AWS infrastructure bootstrap completed successfully"
	@echo "$(LOG_INFO) Verification commands:"
	@echo "  aws iam get-user --user-name $(AWS_IAM_USER_NAME)"
	@echo "  aws iam list-attached-user-policies --user-name $(AWS_IAM_USER_NAME)"
	@echo "  aws pricing describe-services --service-code AmazonEC2 --region us-east-1 --max-items 1"

# ================================================================
# DATABASE SETUP
# ================================================================

db-apply: check ## Apply database schemas (PostgreSQL and MongoDB)
	@echo "$(LOG_INFO) Applying database schemas..."
	
	@echo "$(LOG_INFO) Checking database connectivity..."
	@psql $(POSTGRES_DSN) -c "SELECT version();" >/dev/null 2>&1 || (echo "$(LOG_ERR) Cannot connect to PostgreSQL" && exit 1)
	@mongosh $(MONGO_URI) --eval "db.adminCommand('ping')" --quiet || (echo "$(LOG_ERR) Cannot connect to MongoDB" && exit 1)
	@echo "$(LOG_OK) Database connectivity verified"
	
	@echo "$(LOG_INFO) Applying PostgreSQL schema..."
	@chmod +x db/postgres/apply.sh
	@./db/postgres/apply.sh || (echo "$(LOG_ERR) Failed to apply PostgreSQL schema" && exit 1)
	@echo "$(LOG_OK) PostgreSQL schema applied"
	
	@echo "$(LOG_INFO) Applying MongoDB schema..."
	@chmod +x db/mongo/apply.sh
	@./db/mongo/apply.sh || (echo "$(LOG_ERR) Failed to apply MongoDB schema" && exit 1)
	@echo "$(LOG_OK) MongoDB schema applied"
	
	@echo "$(LOG_OK) Database schemas applied successfully"
	@echo "$(LOG_INFO) Verification commands:"
	@echo "  psql $(POSTGRES_DSN) -c \"\\dt\""
	@echo "  mongosh $(MONGO_URI) --eval \"db.adminCommand('listCollections')\""

db-reset: check ## Reset databases (DESTRUCTIVE - removes all data)
	@echo "$(LOG_WARN) This will DELETE ALL DATA in the databases!"
	@echo "$(LOG_WARN) Press Ctrl+C to cancel, or wait 10 seconds to continue..."
	@sleep 10
	
	@echo "$(LOG_INFO) Resetting PostgreSQL database..."
	@chmod +x db/postgres/reset.sh
	@./db/postgres/reset.sh || (echo "$(LOG_ERR) Failed to reset PostgreSQL" && exit 1)
	
	@echo "$(LOG_INFO) Resetting MongoDB database..."
	@chmod +x db/mongo/reset.sh
	@./db/mongo/reset.sh || (echo "$(LOG_ERR) Failed to reset MongoDB" && exit 1)
	
	@echo "$(LOG_OK) Databases reset completed"

# ================================================================
# LOCAL DEVELOPMENT
# ================================================================

jobs-local: check ## Run jobs locally via Docker Compose
	@echo "$(LOG_INFO) Starting local job execution..."
	
	@echo "$(LOG_INFO) Building Docker images..."
	@docker-compose build || (echo "$(LOG_ERR) Failed to build Docker images" && exit 1)
	
	@echo "$(LOG_INFO) Starting database services..."
	@docker-compose up -d postgres mongo redis || (echo "$(LOG_ERR) Failed to start database services" && exit 1)
	
	@echo "$(LOG_INFO) Waiting for databases to be ready..."
	@sleep 10
	
	@echo "$(LOG_INFO) Running FX updater job..."
	@docker-compose run --rm fx-updater || (echo "$(LOG_ERR) FX updater job failed" && exit 1)
	
	@echo "$(LOG_INFO) Running Azure price sync job..."
	@docker-compose run --rm azure-price-sync || (echo "$(LOG_ERR) Azure price sync job failed" && exit 1)
	
	@echo "$(LOG_INFO) Running AWS price sync job..."
	@docker-compose run --rm aws-price-sync || (echo "$(LOG_ERR) AWS price sync job failed" && exit 1)
	
	@echo "$(LOG_OK) All jobs completed successfully"
	@echo "$(LOG_INFO) Verification commands:"
	@echo "  make verify-data"

run-fx-updater: ## Run only FX updater job locally
	@echo "$(LOG_INFO) Running FX updater job..."
	@docker-compose up -d postgres mongo
	@sleep 5
	@docker-compose run --rm fx-updater

run-azure-price-sync: ## Run only Azure price sync job locally
	@echo "$(LOG_INFO) Running Azure price sync job..."
	@docker-compose up -d postgres mongo
	@sleep 5
	@docker-compose run --rm azure-price-sync

run-aws-price-sync: ## Run only AWS price sync job locally
	@echo "$(LOG_INFO) Running AWS price sync job..."
	@docker-compose up -d postgres mongo
	@sleep 5
	@docker-compose run --rm aws-price-sync

# ================================================================
# PRODUCTION DEPLOYMENT
# ================================================================

deploy-containerapps: check azure-bootstrap ## Deploy jobs to Azure Container Apps with cron scheduling
	@echo "$(LOG_INFO) Deploying jobs to Azure Container Apps..."
	
	@echo "$(LOG_INFO) Creating Container Registry..."
	@chmod +x infra/azure/container_registry.sh
	@./infra/azure/container_registry.sh || (echo "$(LOG_ERR) Failed to create container registry" && exit 1)
	
	@echo "$(LOG_INFO) Building and pushing job images..."
	@chmod +x scripts/build_and_push.sh
	@./scripts/build_and_push.sh || (echo "$(LOG_ERR) Failed to build and push images" && exit 1)
	
	@echo "$(LOG_INFO) Creating Container Apps Environment..."
	@chmod +x infra/azure/container_env.sh
	@./infra/azure/container_env.sh || (echo "$(LOG_ERR) Failed to create container environment" && exit 1)
	
	@echo "$(LOG_INFO) Deploying Container Apps Jobs..."
	@chmod +x infra/azure/container_jobs.sh
	@./infra/azure/container_jobs.sh || (echo "$(LOG_ERR) Failed to deploy container jobs" && exit 1)
	
	@echo "$(LOG_OK) Container Apps deployment completed successfully"
	@echo "$(LOG_INFO) Verification commands:"
	@echo "  az containerapp job list --resource-group $(AZURE_RESOURCE_GROUP)"
	@echo "  az containerapp job show --name finops-fx-updater --resource-group $(AZURE_RESOURCE_GROUP)"

# ================================================================
# VERIFICATION AND MONITORING
# ================================================================

verify-all: ## Verify all components are working
	@echo "$(LOG_INFO) Verifying all system components..."
	
	@echo "$(LOG_INFO) Checking Azure resources..."
	@az group show --name $(AZURE_RESOURCE_GROUP) --output none 2>/dev/null || (echo "$(LOG_ERR) Resource group not found" && exit 1)
	@az storage account show --name $(AZURE_STORAGE_ACCOUNT) --resource-group $(AZURE_RESOURCE_GROUP) --output none 2>/dev/null || (echo "$(LOG_ERR) Storage account not found" && exit 1)
	@az keyvault show --name $(AZURE_KEYVAULT_NAME) --output none 2>/dev/null || (echo "$(LOG_ERR) Key vault not found" && exit 1)
	@echo "$(LOG_OK) Azure resources verified"
	
	@echo "$(LOG_INFO) Checking AWS resources..."
	@aws iam get-user --user-name $(AWS_IAM_USER_NAME) --output none 2>/dev/null || (echo "$(LOG_ERR) AWS IAM user not found" && exit 1)
	@echo "$(LOG_OK) AWS resources verified"
	
	@echo "$(LOG_INFO) Checking database connectivity..."
	@psql $(POSTGRES_DSN) -c "SELECT 1;" >/dev/null 2>&1 || (echo "$(LOG_ERR) PostgreSQL not accessible" && exit 1)
	@mongosh $(MONGO_URI) --eval "db.adminCommand('ping')" --quiet || (echo "$(LOG_ERR) MongoDB not accessible" && exit 1)
	@echo "$(LOG_OK) Database connectivity verified"
	
	@echo "$(LOG_OK) All system components verified successfully"

verify-data: ## Verify data in databases
	@echo "$(LOG_INFO) Verifying data in databases..."
	
	@echo "$(LOG_INFO) Checking PostgreSQL data..."
	@echo "Exchange rates count: $$(psql $(POSTGRES_DSN) -t -c "SELECT COUNT(*) FROM fx_rates;" 2>/dev/null || echo 0)"
	@echo "Price catalog count: $$(psql $(POSTGRES_DSN) -t -c "SELECT COUNT(*) FROM dim_price;" 2>/dev/null || echo 0)"
	
	@echo "$(LOG_INFO) Checking MongoDB data..."
	@echo "Price catalog documents: $$(mongosh $(MONGO_URI) --eval "db.price_catalog.countDocuments()" --quiet 2>/dev/null || echo 0)"
	@echo "Job audit documents: $$(mongosh $(MONGO_URI) --eval "db.jobs_audit.countDocuments()" --quiet 2>/dev/null || echo 0)"
	
	@echo "$(LOG_OK) Data verification completed"

logs: ## View logs from local Docker containers
	@echo "$(LOG_INFO) Showing Docker Compose logs..."
	@docker-compose logs -f --tail=100

logs-azure: ## View logs from Azure Container Apps Jobs
	@echo "$(LOG_INFO) Showing recent Azure Container Apps Job executions..."
	@echo "$(LOG_INFO) FX Updater executions:"
	@az containerapp job execution list --name finops-fx-updater --resource-group $(AZURE_RESOURCE_GROUP) --output table 2>/dev/null || echo "No executions found"
	@echo "$(LOG_INFO) Azure Price Sync executions:"
	@az containerapp job execution list --name finops-azure-price-sync --resource-group $(AZURE_RESOURCE_GROUP) --output table 2>/dev/null || echo "No executions found"
	@echo "$(LOG_INFO) AWS Price Sync executions:"
	@az containerapp job execution list --name finops-aws-price-sync --resource-group $(AZURE_RESOURCE_GROUP) --output table 2>/dev/null || echo "No executions found"

# ================================================================
# CLEANUP AND MAINTENANCE
# ================================================================

clean: ## Clean local Docker resources (containers, volumes, networks)
	@echo "$(LOG_INFO) Cleaning local Docker resources..."
	@docker-compose down --volumes --remove-orphans 2>/dev/null || true
	@docker system prune -f --volumes 2>/dev/null || true
	@echo "$(LOG_OK) Local cleanup completed"

clean-azure: ## Clean Azure resources (DESTRUCTIVE)
	@echo "$(LOG_WARN) This will DELETE ALL AZURE RESOURCES in $(AZURE_RESOURCE_GROUP)!"
	@echo "$(LOG_WARN) Press Ctrl+C to cancel, or wait 15 seconds to continue..."
	@sleep 15
	
	@echo "$(LOG_INFO) Deleting Azure Resource Group..."
	@az group delete --name $(AZURE_RESOURCE_GROUP) --yes --no-wait
	@echo "$(LOG_OK) Azure resource group deletion initiated"

clean-aws: ## Clean AWS resources (DESTRUCTIVE)
	@echo "$(LOG_WARN) This will DELETE AWS IAM USER $(AWS_IAM_USER_NAME)!"
	@echo "$(LOG_WARN) Press Ctrl+C to cancel, or wait 10 seconds to continue..."
	@sleep 10
	
	@echo "$(LOG_INFO) Deleting AWS IAM user..."
	@aws iam detach-user-policy --user-name $(AWS_IAM_USER_NAME) --policy-arn arn:aws:iam::aws:policy/AWSPriceListServiceFullAccess 2>/dev/null || true
	@aws iam delete-access-key --user-name $(AWS_IAM_USER_NAME) --access-key-id $(AWS_ACCESS_KEY_ID) 2>/dev/null || true
	@aws iam delete-user --user-name $(AWS_IAM_USER_NAME) 2>/dev/null || true
	@echo "$(LOG_OK) AWS resources cleaned"

# ================================================================
# DEVELOPMENT UTILITIES
# ================================================================

dev-setup: ## Setup development environment
	@echo "$(LOG_INFO) Setting up development environment..."
	@python -m venv venv
	@echo "$(LOG_INFO) Virtual environment created"
	@echo "$(LOG_INFO) Activate with: source venv/bin/activate (Linux/Mac) or venv\\Scripts\\activate (Windows)"
	@echo "$(LOG_INFO) Then run: pip install -r requirements.txt"

test: ## Run tests (placeholder for future test suite)
	@echo "$(LOG_INFO) Running tests..."
	@echo "$(LOG_WARN) Test suite not yet implemented"
	@echo "$(LOG_INFO) Run job validation with: make verify-data"

lint: ## Run code linting (placeholder for future linting)
	@echo "$(LOG_INFO) Running code linting..."
	@echo "$(LOG_WARN) Linting not yet configured"
	@echo "$(LOG_INFO) Consider adding: flake8, black, mypy to requirements-dev.txt"

status: ## Show system status
	@echo "$(LOG_INFO) System Status Report"
	@echo "$(LOG_INFO) ==================="
	@echo "Environment: $(ENVIRONMENT)"
	@echo "Azure Subscription: $(AZURE_SUBSCRIPTION_ID)"
	@echo "Azure Resource Group: $(AZURE_RESOURCE_GROUP)"
	@echo "AWS Region: $(AWS_REGION)"
	@echo "Database Host: $(POSTGRES_HOST)"
	@echo "MongoDB Host: $(MONGO_HOST)"
	@echo ""
	@echo "$(LOG_INFO) Quick health check:"
	@az account show --query "name" -o tsv 2>/dev/null | sed 's/^/Azure: /' || echo "Azure: Not logged in"
	@aws sts get-caller-identity --query "Account" --output text 2>/dev/null | sed 's/^/AWS Account: /' || echo "AWS: Not configured"
	@docker --version 2>/dev/null || echo "Docker: Not available"
	@docker-compose --version 2>/dev/null || echo "Docker Compose: Not available"

# ================================================================
# END OF MAKEFILE
# ================================================================