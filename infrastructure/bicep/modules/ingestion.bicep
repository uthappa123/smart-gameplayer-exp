// ============================================================================
// Ingestion Module - Event Hubs, API Management, Functions, Web PubSub
// ============================================================================
// Handles high-throughput event ingestion from game clients globally
// ============================================================================

@description('Azure region for resources')
param location string

@description('Project prefix for naming')
param projectPrefix string

@description('Environment (dev, staging, prod)')
param environment string

@description('Resource tags')
param tags object

@description('Enable zone redundancy')
param enableZoneRedundancy bool

@description('Key Vault name for secrets')
param keyVaultName string

@description('Virtual Network ID (reserved for future private endpoint support)')
param vnetId string = ''

@description('Private Endpoint Subnet ID (reserved for future private endpoint support)')
param privateEndpointSubnetId string = ''

@description('Enable private endpoints')
param enablePrivateEndpoints bool

// Variables
var eventHubNamespaceName = '${projectPrefix}-${environment}-evhns-${location}'
var apimName = '${projectPrefix}-${environment}-apim-${location}'
var functionAppName = '${projectPrefix}-${environment}-func-${location}'
var appServicePlanName = '${projectPrefix}-${environment}-asp-${location}'
var storageAccountName = toLower(replace('${projectPrefix}${environment}st${location}', '-', ''))
var webPubSubName = '${projectPrefix}-${environment}-wpbs-${location}'

// ============================================================================
// Event Hubs Namespace (Premium tier for high throughput)
// ============================================================================
resource eventHubNamespace 'Microsoft.EventHub/namespaces@2024-01-01' = {
  name: eventHubNamespaceName
  location: location
  tags: tags
  sku: {
    name: 'Premium'
    tier: 'Premium'
    capacity: 4  // 4 Processing Units (PUs) - scales to 16
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    zoneRedundant: enableZoneRedundancy
    isAutoInflateEnabled: true
    maximumThroughputUnits: 16
    kafkaEnabled: true
    minimumTlsVersion: '1.2'
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    disableLocalAuth: false  // Allow SAS for initial client migration
  }
}

// Event Hub: player-telemetry (QoE metrics, session data)
resource playerTelemetryEventHub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: eventHubNamespace
  name: 'player-telemetry'
  properties: {
    messageRetentionInDays: 7
    partitionCount: 32
    captureDescription: {
      enabled: true
      encoding: 'Avro'
      intervalInSeconds: 300  // 5 minutes
      sizeLimitInBytes: 314572800  // 300 MB
      destination: {
        name: 'EventHubArchive.AzureBlockBlob'
        properties: {
          storageAccountResourceId: dataLakeStorage.id
          blobContainer: 'raw-telemetry'
          archiveNameFormat: '{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}'
        }
      }
    }
  }
}

// Consumer groups for parallel processing
resource telemetryConsumerGroups 'Microsoft.EventHub/namespaces/eventhubs/consumergroups@2024-01-01' = [for cg in ['stream-analytics', 'adx-ingestion', 'ml-inference', 'backup']: {
  parent: playerTelemetryEventHub
  name: cg
}]

// Event Hub: game-events (in-game actions, achievements)
resource gameEventsEventHub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: eventHubNamespace
  name: 'game-events'
  properties: {
    messageRetentionInDays: 7
    partitionCount: 16
    captureDescription: {
      enabled: true
      encoding: 'Avro'
      intervalInSeconds: 300
      sizeLimitInBytes: 314572800
      destination: {
        name: 'EventHubArchive.AzureBlockBlob'
        properties: {
          storageAccountResourceId: dataLakeStorage.id
          blobContainer: 'raw-events'
          archiveNameFormat: '{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}'
        }
      }
    }
  }
}

// Event Hub: chat-events (for toxicity analysis)
resource chatEventsEventHub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: eventHubNamespace
  name: 'chat-events'
  properties: {
    messageRetentionInDays: 7
    partitionCount: 8
    captureDescription: {
      enabled: true
      encoding: 'Avro'
      intervalInSeconds: 300
      sizeLimitInBytes: 314572800
      destination: {
        name: 'EventHubArchive.AzureBlockBlob'
        properties: {
          storageAccountResourceId: dataLakeStorage.id
          blobContainer: 'raw-chat'
          archiveNameFormat: '{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}'
        }
      }
    }
  }
}

// Event Hub: system-health (server metrics, network diagnostics)
resource systemHealthEventHub 'Microsoft.EventHub/namespaces/eventhubs@2024-01-01' = {
  parent: eventHubNamespace
  name: 'system-health'
  properties: {
    messageRetentionInDays: 7
    partitionCount: 8
  }
}

// Authorization rule for Functions and Stream Analytics
resource eventHubSendListenRule 'Microsoft.EventHub/namespaces/authorizationRules@2024-01-01' = {
  parent: eventHubNamespace
  name: 'SendListenRule'
  properties: {
    rights: [
      'Send'
      'Listen'
    ]
  }
}

// ============================================================================
// Data Lake Storage (for Event Hubs Capture and analytics)
// ============================================================================
resource dataLakeStorage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_GRS'
  }
  properties: {
    isHnsEnabled: true  // Hierarchical namespace for Data Lake
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    networkAcls: {
      bypass: 'AzureServices'
      defaultAction: enablePrivateEndpoints ? 'Deny' : 'Allow'
    }
    encryption: {
      services: {
        blob: {
          enabled: true
        }
        file: {
          enabled: true
        }
      }
      keySource: 'Microsoft.Storage'
    }
  }
}

// Blob containers for medallion architecture
resource rawTelemetryContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${dataLakeStorage.name}/default/raw-telemetry'
  properties: {
    publicAccess: 'None'
  }
}

resource rawEventsContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${dataLakeStorage.name}/default/raw-events'
  properties: {
    publicAccess: 'None'
  }
}

resource rawChatContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  name: '${dataLakeStorage.name}/default/raw-chat'
  properties: {
    publicAccess: 'None'
  }
}

// ============================================================================
// API Management (Regional gateway)
// ============================================================================
resource apiManagement 'Microsoft.ApiManagement/service@2023-05-01-preview' = {
  name: apimName
  location: location
  tags: tags
  sku: {
    name: 'Premium'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publisherEmail: 'admin@gaming-platform.com'
    publisherName: 'Gaming Platform'
    virtualNetworkType: enablePrivateEndpoints ? 'Internal' : 'None'
  }
  zones: enableZoneRedundancy ? ['1', '2', '3'] : []
}

// API: Telemetry Ingestion
resource telemetryApi 'Microsoft.ApiManagement/service/apis@2023-05-01-preview' = {
  parent: apiManagement
  name: 'telemetry-ingestion-api'
  properties: {
    displayName: 'Telemetry Ingestion API'
    path: 'telemetry'
    protocols: ['https']
    subscriptionRequired: true
    serviceUrl: 'https://${eventHubNamespace.name}.servicebus.windows.net'
  }
}

// Operation: POST telemetry event
resource telemetryPostOperation 'Microsoft.ApiManagement/service/apis/operations@2023-05-01-preview' = {
  parent: telemetryApi
  name: 'post-telemetry'
  properties: {
    displayName: 'Post Telemetry Event'
    method: 'POST'
    urlTemplate: '/events'
  }
}

// Policy: Rate limiting, validation, circuit breaker
resource telemetryPolicy 'Microsoft.ApiManagement/service/apis/operations/policies@2023-05-01-preview' = {
  parent: telemetryPostOperation
  name: 'policy'
  properties: {
    format: 'xml'
    value: '''
      <policies>
        <inbound>
          <base />
          <rate-limit calls="10000" renewal-period="60" />
          <quota calls="1000000" renewal-period="86400" />
          <validate-jwt header-name="Authorization" failed-validation-httpcode="401">
            <openid-config url="${environment().authentication.loginEndpoint}{tenant-id}/v2.0/.well-known/openid-configuration" />
          </validate-jwt>
          <set-backend-service base-url="https://${eventHubNamespace.name}.servicebus.windows.net/player-telemetry/messages" />
          <authentication-managed-identity resource="https://eventhubs.azure.net" />
        </inbound>
        <backend>
          <retry condition="@(context.Response.StatusCode >= 500)" count="3" interval="2" />
        </backend>
        <outbound>
          <base />
        </outbound>
        <on-error>
          <base />
        </on-error>
      </policies>
    '''
  }
}

// ============================================================================
// Azure Functions (Event processing)
// ============================================================================

// App Service Plan (Premium for VNet integration)
resource appServicePlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: appServicePlanName
  location: location
  tags: tags
  kind: 'elastic'
  sku: {
    name: 'EP1'
    tier: 'ElasticPremium'
    capacity: 1
  }
  properties: {
    maximumElasticWorkerCount: 20
    reserved: false  // Windows
  }
}

// Storage account for Functions
resource funcStorageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: toLower(replace('${projectPrefix}${environment}funcst${location}', '-', ''))
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
  }
}

// Function App
resource functionApp 'Microsoft.Web/sites@2023-01-01' = {
  name: functionAppName
  location: location
  tags: tags
  kind: 'functionapp'
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    siteConfig: {
      netFrameworkVersion: 'v8.0'
      use32BitWorkerProcess: false
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      alwaysOn: true
      appSettings: [
        {
          name: 'FUNCTIONS_EXTENSION_VERSION'
          value: '~4'
        }
        {
          name: 'FUNCTIONS_WORKER_RUNTIME'
          value: 'dotnet-isolated'
        }
        {
          name: 'AzureWebJobsStorage'
          value: 'DefaultEndpointsProtocol=https;AccountName=${funcStorageAccount.name};AccountKey=${funcStorageAccount.listKeys().keys[0].value};EndpointSuffix=core.windows.net'
        }
        {
          name: 'EventHubConnection__fullyQualifiedNamespace'
          value: '${eventHubNamespace.name}.servicebus.windows.net'
        }
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: '@Microsoft.KeyVault(SecretUri=${reference(keyVaultName, '2023-07-01').vaultUri}secrets/appinsights-connection-string)'
        }
      ]
    }
  }
}

// ============================================================================
// Web PubSub (Real-time dashboard updates)
// ============================================================================
resource webPubSub 'Microsoft.SignalRService/webPubSub@2023-08-01-preview' = {
  name: webPubSubName
  location: location
  tags: tags
  sku: {
    name: 'Standard_S1'
    capacity: 1
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    tls: {
      clientCertEnabled: false
    }
    networkACLs: {
      defaultAction: enablePrivateEndpoints ? 'Deny' : 'Allow'
      publicNetwork: {
        allow: ['ClientConnection', 'ServerConnection', 'RESTAPI']
      }
    }
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
  }
}

// ============================================================================
// RBAC Assignments (Managed Identity permissions)
// ============================================================================

// Grant Function App access to Event Hubs
resource funcEventHubRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: eventHubNamespace
  name: guid(functionApp.id, eventHubNamespace.id, 'Azure Event Hubs Data Receiver')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a638d3c7-ab3a-418d-83e6-5f17a39d4fde') // Azure Event Hubs Data Receiver
    principalId: functionApp.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Grant APIM access to Event Hubs
resource apimEventHubRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: eventHubNamespace
  name: guid(apiManagement.id, eventHubNamespace.id, 'Azure Event Hubs Data Sender')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '2b629674-e913-4c01-ae53-ef4638d8f975') // Azure Event Hubs Data Sender
    principalId: apiManagement.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// Outputs
// ============================================================================

output eventHubNamespaceId string = eventHubNamespace.id
output eventHubNamespaceName string = eventHubNamespace.name
output apiManagementGatewayUrl string = 'https://${apiManagement.properties.gatewayUrl}'
output functionAppId string = functionApp.id
output functionAppUrl string = 'https://${functionApp.properties.defaultHostName}'
output webPubSubEndpoint string = 'https://${webPubSub.properties.hostName}'
output dataLakeStorageId string = dataLakeStorage.id
