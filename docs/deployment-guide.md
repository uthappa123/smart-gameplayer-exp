# Deployment Guide - Player Smart Monitoring & Experience Platform

## Overview

This guide provides step-by-step instructions for deploying the complete Player Smart Monitoring & Experience Platform to Azure. The deployment uses Infrastructure as Code (Bicep templates) and follows Azure best practices for security, scalability, and reliability.

## Prerequisites

### Required Tools
- **Azure CLI** (v2.50+): `az --version`
- **Bicep CLI**: Included with Azure CLI 2.20+
- **.NET 8.0 SDK**: For Azure Functions development
- **Node.js 18+**: For client SDKs and web applications
- **Python 3.11+**: For ML pipelines and data processing
- **Git**: For source control
- **VS Code** (recommended): With Azure extensions

### Azure Subscription Requirements
- **Owner** or **Contributor + User Access Administrator** role
- Sufficient quota for:
  - Event Hubs Premium (4-16 PUs per region)
  - Azure Data Explorer (6 x D14_v2 nodes minimum)
  - API Management Premium
  - Azure Functions Premium
  - Azure Machine Learning compute

### Service Principal Setup (for CI/CD)
```bash
# Create service principal for deployment
az ad sp create-for-rbac \
  --name "gaming-platform-deploy" \
  --role Contributor \
  --scopes /subscriptions/{subscription-id}

# Note the appId, password, and tenant values
```

## Deployment Steps

### Phase 1: Initial Setup & Configuration

#### 1.1 Clone Repository
```bash
git clone <repository-url>
cd AzGamingPlayerExp
```

#### 1.2 Configure Parameters
```bash
cd infrastructure/bicep/parameters

# Copy example parameters
cp dev.parameters.json.example dev.parameters.json

# Edit parameters file
code dev.parameters.json
```

**dev.parameters.json** (example):
```json
{
  "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
  "contentVersion": "1.0.0.0",
  "parameters": {
    "environment": {
      "value": "dev"
    },
    "projectPrefix": {
      "value": "gplat"
    },
    "primaryLocation": {
      "value": "eastus"
    },
    "secondaryLocation": {
      "value": "westus"
    },
    "adminEmail": {
      "value": "admin@yourdomain.com"
    },
    "enableZoneRedundancy": {
      "value": true
    },
    "enablePrivateEndpoints": {
      "value": false
    }
  }
}
```

#### 1.3 Login to Azure
```bash
# Login with your Azure account
az login

# Set subscription
az account set --subscription "<subscription-id>"

# Verify
az account show
```

### Phase 2: Deploy Infrastructure

#### 2.1 Validate Bicep Templates
```bash
cd infrastructure/bicep

# Validate main template
az deployment sub validate \
  --location eastus \
  --template-file main.bicep \
  --parameters @parameters/dev.parameters.json
```

#### 2.2 Deploy to Development
```bash
# Deploy infrastructure
az deployment sub create \
  --name "gaming-platform-dev-$(date +%Y%m%d-%H%M%S)" \
  --location eastus \
  --template-file main.bicep \
  --parameters @parameters/dev.parameters.json \
  --verbose

# This will take approximately 30-45 minutes
```

#### 2.3 Capture Deployment Outputs
```bash
# Get deployment outputs
az deployment sub show \
  --name "gaming-platform-dev-20241111-120000" \
  --query properties.outputs > deployment-outputs.json

# View outputs
cat deployment-outputs.json
```

**Important Outputs to Save:**
- Event Hub namespace connection strings
- API Management gateway URLs
- Azure Data Explorer cluster URI
- Application Insights instrumentation key
- Key Vault URI
- Storage account endpoints

### Phase 3: Configure Azure Services

#### 3.1 Configure Key Vault Secrets
```bash
# Set variables from deployment outputs
KEYVAULT_NAME=$(jq -r '.security.value.keyVaultName' deployment-outputs.json)

# Store Application Insights connection string
az keyvault secret set \
  --vault-name $KEYVAULT_NAME \
  --name "appinsights-connection-string" \
  --value "<app-insights-connection-string>"

# Store Synapse SQL admin password
az keyvault secret set \
  --vault-name $KEYVAULT_NAME \
  --name "synapse-sql-admin-password" \
  --value "<strong-password>"

# Store OpenAI API key (if using)
az keyvault secret set \
  --vault-name $KEYVAULT_NAME \
  --name "openai-api-key" \
  --value "<openai-key>"
```

#### 3.2 Configure Azure Data Explorer

**Create database tables and mappings:**
```bash
ADX_CLUSTER_URI=$(jq -r '.analytics.value.adxClusterUri' deployment-outputs.json)

# Tables are created via Bicep scripts, but verify:
az kusto database show \
  --cluster-name $ADX_CLUSTER_NAME \
  --database-name PlayerTelemetry \
  --resource-group $RESOURCE_GROUP
```

**Sample KQL queries for validation:**
```kusto
// Count events in last hour
PlayerSessions
| where Timestamp > ago(1h)
| summarize count() by bin(Timestamp, 5m)
| render timechart

// Average QoE by region
PlayerSessions
| where Timestamp > ago(24h)
| summarize AvgQoE = avg(QoEScore) by Region
| order by AvgQoE desc
```

#### 3.3 Configure Stream Analytics

```bash
STREAM_ANALYTICS_JOB=$(jq -r '.analytics.value.streamAnalyticsJobName' deployment-outputs.json)

# Start Stream Analytics job
az stream-analytics job start \
  --name $STREAM_ANALYTICS_JOB \
  --resource-group $RESOURCE_GROUP \
  --output-start-mode JobStartTime
```

### Phase 4: Deploy Application Services

#### 4.1 Deploy Azure Functions

```bash
cd src/ingestion/event-validator

# Build function app
dotnet build --configuration Release

# Publish to Azure
FUNCTION_APP_NAME=$(jq -r '.ingestion.value.primary.functionAppUrl' deployment-outputs.json | cut -d'/' -f3 | cut -d'.' -f1)

func azure functionapp publish $FUNCTION_APP_NAME --dotnet
```

#### 4.2 Configure API Management

```bash
APIM_NAME="gplat-dev-apim-eastus"
APIM_RG="gplat-dev-rg-eastus"

# Import OpenAPI spec (if available)
az apim api import \
  --resource-group $APIM_RG \
  --service-name $APIM_NAME \
  --path telemetry \
  --specification-path ./docs/api-specification.yaml \
  --specification-format OpenApi

# Configure subscription keys
az apim subscription create \
  --resource-group $APIM_RG \
  --service-name $APIM_NAME \
  --subscription-id "game-client-subscription" \
  --scope "/apis/telemetry-ingestion-api" \
  --display-name "Game Client Subscription"
```

### Phase 5: Deploy Machine Learning Pipelines

#### 5.1 Upload Training Data

```bash
# Upload sample training data to ADLS
STORAGE_ACCOUNT=$(jq -r '.analytics.value.dataLakeStorageEndpoint' deployment-outputs.json | cut -d'/' -f3 | cut -d'.' -f1)

az storage blob upload-batch \
  --account-name $STORAGE_ACCOUNT \
  --destination "gold/churn-features" \
  --source ./data/churn-training-data \
  --auth-mode login
```

#### 5.2 Register ML Pipeline

```bash
cd src/ml/churn-prediction

# Install Azure ML SDK
pip install azure-ai-ml azure-identity

# Submit training job
python train_churn_model.py \
  --data-path "azureml://datastores/workspaceblobstore/paths/gold/churn-features/" \
  --model-type gradient_boosting
```

### Phase 6: Configure Monitoring & Alerts

#### 6.1 Create Alert Rules

```bash
# Alert: QoE degradation > 15% for > 5 minutes
az monitor metrics alert create \
  --name "qoe-degradation-alert" \
  --resource-group $RESOURCE_GROUP \
  --scopes $APPINSIGHTS_ID \
  --condition "avg customMetrics/qoe_score < 60" \
  --window-size 5m \
  --evaluation-frequency 1m \
  --action $ACTION_GROUP_ID \
  --description "QoE score dropped below 60"

# Alert: High Event Hubs throttling
az monitor metrics alert create \
  --name "eventhub-throttling-alert" \
  --resource-group $RESOURCE_GROUP \
  --scopes $EVENTHUB_NAMESPACE_ID \
  --condition "avg ThrottledRequests > 100" \
  --window-size 5m \
  --evaluation-frequency 1m \
  --action $ACTION_GROUP_ID
```

#### 6.2 Configure Action Groups

```bash
# Create action group for Teams notifications
az monitor action-group create \
  --name "liveops-team" \
  --resource-group $RESOURCE_GROUP \
  --short-name "LiveOps" \
  --email-receiver name="LiveOps Team" email="liveops@yourdomain.com" \
  --webhook-receiver name="Teams Webhook" service-uri="<teams-webhook-url>"
```

### Phase 7: Deploy Web Applications

#### 7.1 Build and Deploy Dashboard

```bash
cd src/webapp/liveops-dashboard

# Install dependencies
npm install

# Build for production
npm run build

# Deploy to Static Web App
az staticwebapp deploy \
  --name "gplat-dev-dashboard" \
  --resource-group "gplat-dev-global-rg" \
  --app-location ./dist \
  --api-location ./api
```

### Phase 8: Testing & Validation

#### 8.1 Send Test Events

```bash
# Use Event Hubs client to send test telemetry
cd tests/integration

python send_test_events.py \
  --eventhub-connection "$EVENTHUB_CONNECTION_STRING" \
  --count 1000 \
  --rate 100
```

#### 8.2 Validate Data Flow

```bash
# Check Event Hubs metrics
az monitor metrics list \
  --resource $EVENTHUB_NAMESPACE_ID \
  --metric "IncomingMessages" \
  --start-time $(date -u -d '1 hour ago' '+%Y-%m-%dT%H:%M:%SZ') \
  --interval PT1M

# Query ADX for ingested data
# (Use Azure Data Explorer Web UI or Kusto Explorer)
```

#### 8.3 Validate QoE Scoring

**KQL Query:**
```kusto
PlayerSessions
| where Timestamp > ago(1h)
| project Timestamp, PlayerId, QoEScore, Latency, PacketLoss, FPS
| order by Timestamp desc
| take 100
```

## Post-Deployment Configuration

### Enable Auto-Scale

#### Event Hubs Auto-Inflate
```bash
az eventhubs namespace update \
  --resource-group $RESOURCE_GROUP \
  --name $EVENTHUB_NAMESPACE \
  --enable-auto-inflate true \
  --maximum-throughput-units 16
```

#### ADX Auto-Scale
Auto-scale is configured in Bicep (already enabled).

#### Functions Auto-Scale
Auto-scale is enabled by default with Premium plan.

### Configure Data Retention

#### ADLS Gen2 Lifecycle Management
```bash
# Create lifecycle policy
az storage account management-policy create \
  --account-name $STORAGE_ACCOUNT \
  --policy @lifecycle-policy.json
```

**lifecycle-policy.json:**
```json
{
  "rules": [
    {
      "name": "ArchiveOldData",
      "enabled": true,
      "type": "Lifecycle",
      "definition": {
        "filters": {
          "blobTypes": ["blockBlob"],
          "prefixMatch": ["raw-telemetry/"]
        },
        "actions": {
          "baseBlob": {
            "tierToCool": {"daysAfterModificationGreaterThan": 30},
            "tierToArchive": {"daysAfterModificationGreaterThan": 90}
          }
        }
      }
    }
  ]
}
```

### Backup Configuration

#### ADX Continuous Export
```kusto
.create-or-alter continuous-export PlayerSessionsBackup
to table PlayerSessionsBackup
with (intervalBetweenRuns=1h)
<| PlayerSessions
```

## Deployment Verification Checklist

- [ ] All resource groups created
- [ ] Event Hubs namespace operational
- [ ] API Management gateway responding
- [ ] Azure Functions deployed and running
- [ ] ADX cluster online and ingesting data
- [ ] Stream Analytics job running
- [ ] Data flowing through pipeline (Event Hubs → ADX)
- [ ] QoE scores being calculated
- [ ] ML workspace configured
- [ ] Monitoring alerts configured
- [ ] Dashboards accessible
- [ ] Test events successfully processed

## Troubleshooting

### Common Issues

**Issue: Event Hubs throttling**
- Increase throughput units or processing units
- Check partition distribution
- Verify consumer group configuration

**Issue: ADX ingestion failures**
- Check data connection status
- Verify JSON mapping
- Review ingestion errors: `.show ingestion failures`

**Issue: Functions not triggering**
- Verify Event Hubs connection string
- Check consumer group existence
- Review Application Insights logs

**Issue: Stream Analytics job failing**
- Validate input/output connections
- Test query syntax in portal
- Check streaming units allocation

### Diagnostic Commands

```bash
# Check Event Hubs health
az eventhubs namespace show \
  --resource-group $RESOURCE_GROUP \
  --name $EVENTHUB_NAMESPACE \
  --query "status"

# Check ADX cluster state
az kusto cluster show \
  --resource-group $RESOURCE_GROUP \
  --name $ADX_CLUSTER \
  --query "state"

# View Function logs
az functionapp log tail \
  --name $FUNCTION_APP_NAME \
  --resource-group $RESOURCE_GROUP

# Check Stream Analytics errors
az stream-analytics job show \
  --resource-group $RESOURCE_GROUP \
  --name $STREAM_ANALYTICS_JOB \
  --query "provisioningState"
```

## Multi-Region Deployment

To deploy to additional regions (EU, Asia, etc.):

```bash
# Deploy secondary region
az deployment sub create \
  --name "gaming-platform-dev-eu-$(date +%Y%m%d-%H%M%S)" \
  --location westeurope \
  --template-file main.bicep \
  --parameters @parameters/dev-eu.parameters.json
```

Repeat for each region, then configure Front Door for global routing.

## CI/CD Pipeline Setup

### Azure DevOps

See `.azuredevops/pipelines/main.yml` for complete pipeline definition.

```bash
# Create pipeline in Azure DevOps
az pipelines create \
  --name "gaming-platform-cicd" \
  --repository <repo-url> \
  --branch main \
  --yml-path .azuredevops/pipelines/main.yml
```

### GitHub Actions

See `.github/workflows/deploy.yml` for complete workflow.

## Cost Optimization

### Reserved Instances
- Purchase 3-year RIs for:
  - Event Hubs Premium (save 65%)
  - ADX D14_v2 nodes (save 72%)
  - API Management Premium (save 38%)

### Auto-Pause (Non-Production)
```bash
# Auto-pause ADX cluster in dev/staging
az kusto cluster update \
  --resource-group $RESOURCE_GROUP \
  --name $ADX_CLUSTER \
  --enable-auto-stop true
```

## Security Hardening

### Enable Private Endpoints (Production)
Update parameters:
```json
{
  "enablePrivateEndpoints": {
    "value": true
  }
}
```

### Rotate Keys
```bash
# Rotate Event Hubs keys
az eventhubs namespace authorization-rule keys renew \
  --resource-group $RESOURCE_GROUP \
  --namespace-name $EVENTHUB_NAMESPACE \
  --name SendListenRule \
  --key Primary

# Update Key Vault secret
az keyvault secret set \
  --vault-name $KEYVAULT_NAME \
  --name "eventhub-connection-string" \
  --value "<new-connection-string>"
```

## Next Steps

1. **Load Test**: Run load tests to validate capacity
2. **Disaster Recovery**: Test failover procedures
3. **Documentation**: Update runbooks with environment-specific details
4. **Training**: Onboard LiveOps team to dashboards and alerts
5. **Onboarding**: Integrate first game title

## Support

For deployment issues:
- Check [Troubleshooting Guide](docs/troubleshooting.md)
- Review [Architecture Documentation](docs/architecture.md)
- Contact platform team: platform-support@yourdomain.com

---

**Deployment completed successfully! 🎮🚀**
