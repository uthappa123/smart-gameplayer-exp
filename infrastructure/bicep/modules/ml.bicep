// ============================================================================
// Machine Learning Module - Azure ML, OpenAI, Content Safety
// ============================================================================

@description('Azure region for resources')
param location string

@description('Project prefix for naming')
param projectPrefix string

@description('Environment (dev, staging, prod)')
param environment string

@description('Resource tags')
param tags object

@description('Key Vault name')
param keyVaultName string

@description('Storage Account ID for ML workspace')
param storageAccountId string

@description('Application Insights ID')
param applicationInsightsId string

@description('Virtual Network ID')
param vnetId string = ''

@description('Private Endpoint Subnet ID')
param privateEndpointSubnetId string = ''

@description('Enable private endpoints')
param enablePrivateEndpoints bool

// Variables
var mlWorkspaceName = '${projectPrefix}-${environment}-mlw'
var openAiName = '${projectPrefix}-${environment}-openai'
var contentSafetyName = '${projectPrefix}-${environment}-contentsafety'

// ============================================================================
// Azure Machine Learning Workspace
// ============================================================================
resource mlWorkspace 'Microsoft.MachineLearningServices/workspaces@2024-04-01' = {
  name: mlWorkspaceName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    friendlyName: 'Gaming ML Workspace'
    storageAccount: storageAccountId
    applicationInsights: applicationInsightsId
    keyVault: resourceId('Microsoft.KeyVault/vaults', keyVaultName)
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    hbiWorkspace: false
  }
}

// ============================================================================
// Azure OpenAI Service
// ============================================================================
resource openAi 'Microsoft.CognitiveServices/accounts@2023-10-01-preview' = {
  name: openAiName
  location: location
  tags: tags
  kind: 'OpenAI'
  sku: {
    name: 'S0'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    customSubDomainName: openAiName
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    networkAcls: {
      defaultAction: 'Allow'
    }
  }
}

// GPT-4o deployment for complex analysis
resource gpt4Deployment 'Microsoft.CognitiveServices/accounts/deployments@2023-10-01-preview' = {
  parent: openAi
  name: 'gpt-4o'
  sku: {
    name: 'Standard'
    capacity: 100
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'gpt-4o'
      version: '2024-05-13'
    }
    raiPolicyName: 'Microsoft.Default'
  }
}

// GPT-4o-mini deployment for high-volume tasks
resource gpt4MiniDeployment 'Microsoft.CognitiveServices/accounts/deployments@2023-10-01-preview' = {
  parent: openAi
  name: 'gpt-4o-mini'
  sku: {
    name: 'Standard'
    capacity: 500
  }
  properties: {
    model: {
      format: 'OpenAI'
      name: 'gpt-4o-mini'
      version: '2024-07-18'
    }
    raiPolicyName: 'Microsoft.Default'
  }
  dependsOn: [
    gpt4Deployment
  ]
}

// ============================================================================
// Azure AI Content Safety
// ============================================================================
resource contentSafety 'Microsoft.CognitiveServices/accounts@2023-10-01-preview' = {
  name: contentSafetyName
  location: location
  tags: tags
  kind: 'ContentSafety'
  sku: {
    name: 'S0'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    customSubDomainName: contentSafetyName
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
  }
}

// ============================================================================
// Outputs
// ============================================================================

output mlWorkspaceId string = mlWorkspace.id
output mlWorkspaceName string = mlWorkspace.name
output openAiEndpoint string = openAi.properties.endpoint
output openAiId string = openAi.id
output contentSafetyEndpoint string = contentSafety.properties.endpoint
output contentSafetyId string = contentSafety.id
