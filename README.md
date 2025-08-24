# FinOps - Cloud Cost Management Platform

## Overview

FinOps is a cloud cost management platform that unifies AWS and Azure costs, normalizes pricing in BRL, and enables flexible analysis by business units (product, team, customer, project, environment, cost_center).

This initial phase focuses on infrastructure provisioning, data models, and 3 collection jobs (PTAX exchange rates, Azure catalog in BRL, AWS catalog in USD) - 100% CLI/script driven, no GUI.

### Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           FinOps Architecture                            │
├─────────────────────────────────────────────────────────────────────────┤
│  Data Sources           │  Processing            │  Storage              │
│                         │                        │                       │
│  ┌─────────────────┐   │  ┌──────────────────┐  │  ┌─────────────────┐  │
│  │ BCB PTAX API    │──→│  │ fx_updater       │──→│  │ PostgreSQL      │  │
│  │ (Hourly)        │   │  │ (Hourly cron)    │  │  │ - fx_rates      │  │
│  └─────────────────┘   │  └──────────────────┘  │  │ - dim_price     │  │
│                         │                        │  │ - fact_costs    │  │
│  ┌─────────────────┐   │  ┌──────────────────┐  │  └─────────────────┘  │
│  │ Azure Retail    │──→│  │ azure_price_sync │──→│                       │
│  │ API (BRL)       │   │  │ (Daily cron)     │  │  ┌─────────────────┐  │
│  └─────────────────┘   │  └──────────────────┘  │  │ MongoDB         │  │
│                         │                        │  │ - price_catalog │  │
│  ┌─────────────────┐   │  ┌──────────────────┐  │  │ - jobs_audit    │  │
│  │ AWS Price List  │──→│  │ aws_price_sync   │──→│  │ - mappings      │  │
│  │ API (USD)       │   │  │ (Daily cron)     │  │  └─────────────────┘  │
│  └─────────────────┘   │  └──────────────────┘  │                       │
│                         │                        │  ┌─────────────────┐  │
│                         │                        │  │ Azure Storage   │  │
│                         │                        │  │ - finops-raw    │  │
│                         │                        │  │ - finops-catalog│  │
│                         │                        │  └─────────────────┘  │
└─────────────────────────────────────────────────────────────────────────┘

Execution: Docker Compose (local) + Azure Container Apps Jobs (production)
```

## Prerequisites

- Python 3.12+
- Docker & Docker Compose
- Azure CLI 2.50+
- AWS CLI 2.13+
- PostgreSQL client (psql)
- MongoDB client (mongosh)
- Make

## Quick Start

### 1. Environment Setup

```bash
# Clone and setup
git clone <repository-url>
cd finops-claude-code

# Copy and configure environment
cp .env.example .env
# Edit .env with your settings (see Environment Variables section)

# Validate environment and dependencies
make check

# Create Python virtual environment (optional, for local development)
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
pip install -r requirements.txt
```

### 2. Infrastructure Bootstrap

```bash
# Login to cloud providers
az login
aws configure

# Bootstrap Azure resources
make azure-bootstrap

# Bootstrap AWS resources
make aws-bootstrap

# Apply database schemas
make db-apply
```

### 3. Local Execution

```bash
# Run jobs locally via Docker Compose
make jobs-local

# Or run individual jobs
make run-fx-updater
make run-azure-price-sync
make run-aws-price-sync

# Verify data ingestion
make verify-data
```

### 4. Production Deployment

```bash
# Deploy jobs to Azure Container Apps with cron scheduling
make deploy-containerapps

# Verify deployment
make verify-all
```

## Environment Variables

| Variable | Description | Example | Required |
|----------|-------------|---------|----------|
| **Azure Configuration** |||
| `AZURE_SUBSCRIPTION_ID` | Azure Subscription ID | `12345678-1234-1234-1234-123456789012` | ✅ |
| `AZURE_TENANT_ID` | Azure Tenant ID | `87654321-4321-4321-4321-210987654321` | ✅ |
| `AZURE_CLIENT_ID` | Service Principal Client ID | `11111111-1111-1111-1111-111111111111` | ✅ |
| `AZURE_CLIENT_SECRET` | Service Principal Secret | `your-client-secret` | ✅ |
| `AZURE_RESOURCE_GROUP` | Resource Group name | `rg-finops-prod` | ✅ |
| `AZURE_LOCATION` | Azure region | `Brazil South` | ✅ |
| `AZURE_STORAGE_ACCOUNT` | Storage Account name | `stfinopsprod` | ✅ |
| `AZURE_KEY_VAULT` | Key Vault name | `kv-finops-prod` | ✅ |
| **AWS Configuration** |||
| `AWS_ACCESS_KEY_ID` | AWS Access Key ID | `AKIA...` | ✅ |
| `AWS_SECRET_ACCESS_KEY` | AWS Secret Access Key | `your-secret-key` | ✅ |
| `AWS_REGION` | AWS Default Region | `us-east-1` | ✅ |
| `AWS_IAM_USER_NAME` | IAM User for Pricing API | `finops-pricing-reader` | ✅ |
| **Database Configuration** |||
| `POSTGRES_HOST` | PostgreSQL hostname | `localhost` | ✅ |
| `POSTGRES_PORT` | PostgreSQL port | `5432` | ✅ |
| `POSTGRES_DB` | Database name | `finops` | ✅ |
| `POSTGRES_USER` | Database user | `finops_user` | ✅ |
| `POSTGRES_PASSWORD` | Database password | `secure_password` | ✅ |
| `POSTGRES_DSN` | Full connection string | `postgresql://user:pass@host:5432/db` | ✅ |
| `MONGO_HOST` | MongoDB hostname | `localhost` | ✅ |
| `MONGO_PORT` | MongoDB port | `27017` | ✅ |
| `MONGO_DB` | MongoDB database | `finops` | ✅ |
| `MONGO_USER` | MongoDB user | `finops_user` | ❌ |
| `MONGO_PASSWORD` | MongoDB password | `secure_password` | ❌ |
| `MONGO_URI` | Full MongoDB URI | `mongodb://user:pass@host:27017/db` | ✅ |
| **Job Configuration** |||
| `JOB_LOG_LEVEL` | Logging level | `INFO` | ❌ |
| `JOB_RETRY_COUNT` | HTTP retry attempts | `3` | ❌ |
| `JOB_RETRY_DELAY` | Retry delay in seconds | `5` | ❌ |
| `TIMEZONE` | Application timezone | `America/Sao_Paulo` | ❌ |

## Makefile Targets

### Available Commands

```bash
make help                  # Show all available targets with descriptions
make check                 # Validate environment and dependencies
make azure-bootstrap       # Create Azure infrastructure
make aws-bootstrap         # Create AWS IAM user and policies
make db-apply             # Apply database schemas
make jobs-local           # Run jobs locally via Docker Compose
make deploy-containerapps # Deploy jobs to Azure Container Apps
make verify-all           # Verify all components are working
make verify-data          # Verify data in databases
make clean                # Clean local Docker resources
make status               # Show system status
```

### Individual Job Execution

```bash
make run-fx-updater       # Run only FX updater job
make run-azure-price-sync # Run only Azure price sync job
make run-aws-price-sync   # Run only AWS price sync job
```

### Monitoring and Logs

```bash
make logs                 # View local Docker logs
make logs-azure           # View Azure Container Apps logs
```

## Step-by-Step Setup Guide

### Step 1: Environment Validation

```bash
# Validate all prerequisites
make check
```

This command will verify:
- .env file exists and contains required variables
- All CLI tools are installed (az, aws, docker, psql, mongosh)
- Authentication to Azure and AWS
- Database connectivity

### Step 2: Azure Infrastructure Bootstrap

```bash
# Login to Azure (if not done)
az login

# Create all Azure resources
make azure-bootstrap
```

This creates:
- Resource Group
- Storage Account with containers (finops-raw, finops-catalog)
- App Registration (Service Principal)
- Key Vault with stored secrets

**Verification:**
```bash
# Automatically included in the bootstrap process
# Manual verification if needed:
az group show --name $AZURE_RESOURCE_GROUP
az storage account show --name $AZURE_STORAGE_ACCOUNT --resource-group $AZURE_RESOURCE_GROUP
az keyvault show --name $AZURE_KEYVAULT_NAME
```

### Step 3: AWS Infrastructure Bootstrap

```bash
# Configure AWS CLI (if not done)
aws configure

# Create AWS IAM user and policies
make aws-bootstrap
```

This creates:
- IAM user with Pricing API access
- Necessary policies attached
- Access keys generated

**Verification:**
```bash
# Automatically included in the bootstrap process
# Manual verification if needed:
aws iam get-user --user-name $AWS_IAM_USER_NAME
aws iam list-attached-user-policies --user-name $AWS_IAM_USER_NAME
aws pricing describe-services --service-code AmazonEC2 --region us-east-1 --max-items 1
```

### Step 4: Database Schema Application

```bash
# Apply PostgreSQL and MongoDB schemas
make db-apply
```

This applies:
- PostgreSQL schema: fx_rates, dim_price, fact_costs tables
- MongoDB collections: price_catalog, jobs_audit, mappings
- Indexes and constraints

**Verification:**
```bash
# Automatically included in the db-apply process
# Manual verification if needed:
psql $POSTGRES_DSN -c "\dt"
mongosh $MONGO_URI --eval "db.adminCommand('listCollections')"
```

### Step 5: Local Job Execution

```bash
# Run all jobs locally (includes database startup)
make jobs-local

# Or run individual jobs
make run-fx-updater
make run-azure-price-sync
make run-aws-price-sync

# Verify data was ingested correctly
make verify-data
```

This process:
- Starts local databases (PostgreSQL, MongoDB, Redis)
- Builds Docker images for all jobs
- Executes jobs sequentially
- Validates data ingestion

**Verification:**
```bash
# Use the built-in verification command
make verify-data

# Or manual verification:
psql $POSTGRES_DSN -c "SELECT * FROM fx_rates ORDER BY valid_from_utc DESC LIMIT 5;"
psql $POSTGRES_DSN -c "SELECT COUNT(*) FROM dim_price WHERE provider = 'azure';"
mongosh $MONGO_URI --eval "db.jobs_audit.find().sort({started_at: -1}).limit(5)"
```

### Step 6: Production Deployment

```bash
# Deploy jobs to Azure Container Apps with cron scheduling
make deploy-containerapps

# Verify all components are working
make verify-all
```

This process:
- Creates Container Registry
- Builds and pushes Docker images
- Creates Container Apps Environment
- Deploys all 3 jobs with cron schedules
- Configures environment variables from Key Vault

**Verification:**
```bash
# Use the built-in verification command
make verify-all

# Or check specific components:
az containerapp job list --resource-group $AZURE_RESOURCE_GROUP
az containerapp job show --name finops-fx-updater --resource-group $AZURE_RESOURCE_GROUP

# Monitor job executions
make logs-azure
```

## Idempotency and Natural Keys

### Hash-Based Deduplication

All data ingestion uses deterministic SHA-256 hashes to prevent duplicates:

**Exchange Rates:**
```python
hash_key = sha256(f"{currency_pair}|{valid_from_utc}|{rate}|{source}")
```

**Price Catalog:**
```python
hash_key = sha256(f"{provider}|{sku}|{region}|{currency}|{unit}|{effective_start}|{unit_price}")
```

### Versioning Strategy

- **dim_price**: When price changes, previous record gets `effective_end_utc` updated and new version created with `version` incremented
- **fx_rates**: Hourly snapshots with `valid_from_utc` as natural key
- **Re-execution safety**: Jobs can be run multiple times without creating duplicates

### Example Hash Generation

```sql
-- Check hash distribution in dim_price
SELECT 
    provider,
    COUNT(*) as total_records,
    COUNT(DISTINCT hash_key) as unique_hashes
FROM dim_price 
GROUP BY provider;
```

## Troubleshooting

### Common Authentication Issues

**Azure Authentication:**
```bash
# Check current login
az account show

# Re-authenticate if needed
az login --tenant $AZURE_TENANT_ID

# Test service principal
az login --service-principal -u $AZURE_CLIENT_ID -p $AZURE_CLIENT_SECRET --tenant $AZURE_TENANT_ID
```

**AWS Authentication:**
```bash
# Check current credentials
aws sts get-caller-identity

# Test Pricing API access
aws pricing describe-services --region us-east-1 --max-items 1
```

### Common Quota and Rate Limiting

**Azure Retail API (429 errors):**
- Default: 300 requests per minute
- Implementation uses exponential backoff
- Check job logs for retry attempts

**AWS Price List API:**
- Bulk API: 10 requests per second
- GetProducts API: 20 requests per second
- Implementation includes pagination handling

**Database Connection Issues:**
```bash
# Test PostgreSQL connection
psql $POSTGRES_DSN -c "SELECT version();"

# Test MongoDB connection
mongosh $MONGO_URI --eval "db.adminCommand('ping')"
```

### Job Execution Issues

**Check Docker logs:**
```bash
# View all container logs
make logs

# Or specific containers
docker-compose logs fx-updater
docker-compose logs azure-price-sync
docker-compose logs aws-price-sync
```

**Check Container Apps logs:**
```bash
# View Azure Container Apps execution history
make logs-azure

# Or specific job logs
az containerapp job execution logs show \
    --name finops-fx-updater \
    --job-execution-name <execution-name> \
    --resource-group $AZURE_RESOURCE_GROUP
```

**System Health Check:**
```bash
# Quick system status overview
make status

# Comprehensive verification
make verify-all
```

## Useful Queries

### PostgreSQL Queries

**Exchange Rate Analysis:**
```sql
-- Latest exchange rates
SELECT 
    currency_pair,
    rate,
    valid_from_utc,
    fetched_at_utc
FROM fx_rates 
WHERE currency_pair = 'USD_BRL'
ORDER BY valid_from_utc DESC 
LIMIT 10;

-- Price catalog statistics
SELECT 
    provider,
    currency,
    COUNT(*) as total_prices,
    AVG(unit_price_brl) as avg_price_brl,
    MIN(effective_start_utc) as oldest_price,
    MAX(effective_start_utc) as newest_price
FROM dim_price 
WHERE effective_end_utc IS NULL
GROUP BY provider, currency
ORDER BY provider, currency;

-- Version history for specific SKU
SELECT 
    sku,
    version,
    unit_price_original,
    unit_price_brl,
    effective_start_utc,
    effective_end_utc
FROM dim_price 
WHERE sku = 'DZH318Z0BPS6' 
ORDER BY version DESC;
```

**Data Quality Checks:**
```sql
-- Check for duplicate hashes (should be 0)
SELECT 
    hash_key,
    COUNT(*) as duplicate_count
FROM dim_price 
GROUP BY hash_key 
HAVING COUNT(*) > 1;

-- Check missing exchange rates
SELECT 
    DATE(valid_from_utc) as date,
    COUNT(*) as hourly_records
FROM fx_rates 
WHERE currency_pair = 'USD_BRL'
    AND valid_from_utc >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY DATE(valid_from_utc)
ORDER BY date DESC;
```

### MongoDB Queries

**Price Catalog Analysis:**
```javascript
// Count by provider and currency
db.price_catalog.aggregate([
    {
        $group: {
            _id: {
                provider: "$provider",
                currency: "$currencyCode"
            },
            count: { $sum: 1 }
        }
    },
    { $sort: { "_id.provider": 1, "_id.currency": 1 } }
])

// Latest Azure prices sample
db.price_catalog.find({
    provider: "azure"
}).sort({
    fetched_at: -1
}).limit(3)

// Job execution audit
db.jobs_audit.find().sort({
    started_at: -1
}).limit(5)

// Failed job executions
db.jobs_audit.find({
    status: "failed"
}).sort({
    started_at: -1
})
```

**Data Validation:**
```javascript
// Check price data completeness
db.price_catalog.find({
    $or: [
        { unitPrice: null },
        { unitPrice: { $exists: false } },
        { unitPrice: 0 }
    ]
}).count()

// Regional distribution
db.price_catalog.aggregate([
    {
        $group: {
            _id: "$armRegionName",
            count: { $sum: 1 }
        }
    },
    { $sort: { count: -1 } },
    { $limit: 10 }
])
```

## Cron Schedules

The following schedules are configured in Azure Container Apps Jobs:

| Job | Schedule | Description |
|-----|----------|-------------|
| `fx-updater` | `0 * * * *` | Every hour at minute 0 |
| `azure-price-sync` | `15 3 * * *` | Daily at 3:15 AM UTC |
| `aws-price-sync` | `45 3 * * *` | Daily at 3:45 AM UTC |

**SLO Targets:**
- PTAX exchange rates: ≤ 1 hour freshness
- Price catalogs: ≤ 24 hours freshness

## Development

### Local Development Without Docker

```bash
# Create virtual environment
python -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Run individual jobs
python jobs/fx_updater/main.py
python jobs/azure_price_sync/main.py
python jobs/aws_price_sync/main.py
```

### Adding New Jobs

1. Create job directory under `jobs/`
2. Implement `main.py` with standard logging and error handling
3. Add Docker service to `docker-compose.yml`
4. Add Makefile targets for local and production deployment
5. Update Container Apps deployment script

### Database Migrations

```bash
# Apply new schemas
make db-apply

# Reset databases (destructive)
make db-reset

# Verify schema application
make verify-data
```

## Security Notes

- All secrets stored in Azure Key Vault
- Service Principal follows least privilege principle
- Database passwords should be rotated every 90 days
- Storage Account uses managed identity where possible
- No secrets logged in application output

## Support

For issues and contributions, please use the project's issue tracker.

**Common Commands Quick Reference:**
```bash
# Show all available commands
make help

# Complete setup from scratch
make check && make azure-bootstrap && make aws-bootstrap && make db-apply

# Test locally
make jobs-local

# Deploy to production
make deploy-containerapps

# System health checks
make verify-all
make status

# View logs
make logs          # Local Docker logs
make logs-azure    # Azure Container Apps logs

# Clean local environment
make clean

# Emergency reset (local only)
make clean && make db-reset
```

## Typical Workflow

For a complete setup from zero:

```bash
# 1. Setup environment
cp .env.example .env
# Edit .env with your configuration

# 2. Validate everything
make check

# 3. Create cloud infrastructure
make azure-bootstrap
make aws-bootstrap

# 4. Setup databases
make db-apply

# 5. Test locally
make jobs-local
make verify-data

# 6. Deploy to production
make deploy-containerapps
make verify-all
```

For daily development:

```bash
# Quick local testing
make jobs-local

# Check system status
make status

# View recent logs
make logs
```