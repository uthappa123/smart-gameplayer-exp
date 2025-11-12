// ============================================================================
// Player Smart Monitoring & Experience Platform - Main Bicep Template
// ============================================================================
// This is the main orchestration template that deploys all Azure resources
// for the gaming telemetry platform
// ============================================================================

targetScope = 'subscription'

// Parameters
@description('Environment name (dev, staging, prod)')
@allowed(['dev', 'staging', 'prod'])
param environment string = 'dev'

@description('Primary Azure region for deployment')
param primaryLocation string = 'eastus'

@description('Secondary Azure region for geo-redundancy')
param secondaryLocation string = 'westus'

@description('Project name prefix for resource naming')
@maxLength(8)
param projectPrefix string = 'gplat'

@description('Tags to apply to all resources')
param tags object = {
  Project: 'Gaming Player Experience Platform'
  Environment: environment
  ManagedBy: 'Bicep'
  CostCenter: 'Gaming-Platform'
}

@description('Enable zone redundancy for supported services')
param enableZoneRedundancy bool = true

@description('Enable private endpoints for enhanced security')
param enablePrivateEndpoints bool = true

@description('Administrator email for alerts and notifications')
param adminEmail string

// Variables
var resourceGroupName = '${projectPrefix}-${environment}-rg'
var primaryRgName = '${resourceGroupName}-${primaryLocation}'
var secondaryRgName = '${resourceGroupName}-${secondaryLocation}'
var globalRgName = '${projectPrefix}-${environment}-global-rg'

// Resource Groups
resource primaryResourceGroup 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: primaryRgName
  location: primaryLocation
  tags: union(tags, {
    Region: 'Primary'
  })
}

resource secondaryResourceGroup 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: secondaryRgName
  location: secondaryLocation
  tags: union(tags, {
    Region: 'Secondary'
  })
}

resource globalResourceGroup 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: globalRgName
  location: primaryLocation
  tags: union(tags, {
    Region: 'Global'
  })
}

// ============================================================================
// Security & Identity Module
// ============================================================================
module security 'modules/security.bicep' = {
  scope: primaryResourceGroup
  name: 'security-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
  }
}

// ============================================================================
// Networking Module
// ============================================================================
module networking 'modules/networking.bicep' = {
  scope: primaryResourceGroup
  name: 'networking-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    enablePrivateEndpoints: enablePrivateEndpoints
  }
}

// ============================================================================
// Ingestion Layer (Event Hubs, API Management, Functions)
// ============================================================================
module ingestionPrimary 'modules/ingestion.bicep' = {
  scope: primaryResourceGroup
  name: 'ingestion-primary-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    enableZoneRedundancy: enableZoneRedundancy
    keyVaultName: security.outputs.keyVaultName
    vnetId: networking.outputs.vnetId
    privateEndpointSubnetId: networking.outputs.privateEndpointSubnetId
    enablePrivateEndpoints: enablePrivateEndpoints
  }
}

module ingestionSecondary 'modules/ingestion.bicep' = {
  scope: secondaryResourceGroup
  name: 'ingestion-secondary-deployment'
  params: {
    location: secondaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    enableZoneRedundancy: enableZoneRedundancy
    keyVaultName: security.outputs.keyVaultName
    vnetId: networking.outputs.vnetId
    privateEndpointSubnetId: networking.outputs.privateEndpointSubnetId
    enablePrivateEndpoints: enablePrivateEndpoints
  }
}

// ============================================================================
// Analytics Layer (ADX, ADLS, Synapse, Databricks)
// ============================================================================
module analytics 'modules/analytics.bicep' = {
  scope: primaryResourceGroup
  name: 'analytics-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    enableZoneRedundancy: enableZoneRedundancy
    keyVaultName: security.outputs.keyVaultName
    vnetId: networking.outputs.vnetId
    privateEndpointSubnetId: networking.outputs.privateEndpointSubnetId
    enablePrivateEndpoints: enablePrivateEndpoints
    eventHubNamespaceId: ingestionPrimary.outputs.eventHubNamespaceId
  }
}

// ============================================================================
// Machine Learning Module (Azure ML, OpenAI, Content Safety)
// ============================================================================
module ml 'modules/ml.bicep' = {
  scope: primaryResourceGroup
  name: 'ml-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    keyVaultName: security.outputs.keyVaultName
    storageAccountId: analytics.outputs.dataLakeStorageId
    applicationInsightsId: monitoring.outputs.applicationInsightsId
    vnetId: networking.outputs.vnetId
    privateEndpointSubnetId: networking.outputs.privateEndpointSubnetId
    enablePrivateEndpoints: enablePrivateEndpoints
  }
}

// ============================================================================
// Monitoring & Observability Module
// ============================================================================
module monitoring 'modules/monitoring.bicep' = {
  scope: primaryResourceGroup
  name: 'monitoring-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    adminEmail: adminEmail
    eventHubNamespaceId: ingestionPrimary.outputs.eventHubNamespaceId
    adxClusterId: analytics.outputs.adxClusterId
    functionAppId: ingestionPrimary.outputs.functionAppId
  }
}

// ============================================================================
// Automation & Orchestration Module (Event Grid, Logic Apps)
// ============================================================================
module automation 'modules/automation.bicep' = {
  scope: primaryResourceGroup
  name: 'automation-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    eventHubNamespaceId: ingestionPrimary.outputs.eventHubNamespaceId
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    adminEmail: adminEmail
  }
}

// ============================================================================
// Web Application Module (Static Web App, Web PubSub)
// ============================================================================
module webapp 'modules/webapp.bicep' = {
  scope: globalResourceGroup
  name: 'webapp-deployment'
  params: {
    location: primaryLocation
    projectPrefix: projectPrefix
    environment: environment
    tags: tags
    apiManagementEndpoint: ingestionPrimary.outputs.apiManagementGatewayUrl
  }
}

// ============================================================================
// Outputs
// ============================================================================

output resourceGroups object = {
  primary: primaryRgName
  secondary: secondaryRgName
  global: globalRgName
}

output ingestion object = {
  primary: {
    eventHubNamespace: ingestionPrimary.outputs.eventHubNamespaceName
    apiManagementGateway: ingestionPrimary.outputs.apiManagementGatewayUrl
    functionAppUrl: ingestionPrimary.outputs.functionAppUrl
  }
  secondary: {
    eventHubNamespace: ingestionSecondary.outputs.eventHubNamespaceName
    apiManagementGateway: ingestionSecondary.outputs.apiManagementGatewayUrl
    functionAppUrl: ingestionSecondary.outputs.functionAppUrl
  }
}

output analytics object = {
  adxClusterUri: analytics.outputs.adxClusterUri
  dataLakeStorageEndpoint: analytics.outputs.dataLakeStorageEndpoint
  synapseWorkspaceUrl: analytics.outputs.synapseWorkspaceUrl
}

output ml object = {
  workspaceName: ml.outputs.mlWorkspaceName
  openAiEndpoint: ml.outputs.openAiEndpoint
  contentSafetyEndpoint: ml.outputs.contentSafetyEndpoint
}

output monitoring object = {
  applicationInsightsInstrumentationKey: monitoring.outputs.applicationInsightsInstrumentationKey
  logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
  grafanaEndpoint: monitoring.outputs.grafanaEndpoint
}

output webapp object = {
  staticWebAppUrl: webapp.outputs.staticWebAppUrl
  webPubSubEndpoint: webapp.outputs.webPubSubEndpoint
}

output security object = {
  keyVaultUri: security.outputs.keyVaultUri
  managedIdentityId: security.outputs.managedIdentityId
}
