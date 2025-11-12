// ============================================================================
// Web Application Module - Static Web App, Web PubSub
// ============================================================================

@description('Azure region for resources')
param location string

@description('Project prefix for naming')
param projectPrefix string

@description('Environment (dev, staging, prod)')
param environment string

@description('Resource tags')
param tags object

@description('API Management endpoint URL')
param apiManagementEndpoint string

// Variables
var staticWebAppName = '${projectPrefix}-${environment}-swa'
var webPubSubName = '${projectPrefix}-${environment}-wpbs'

// ============================================================================
// Azure Static Web App (Dashboard)
// ============================================================================
resource staticWebApp 'Microsoft.Web/staticSites@2023-01-01' = {
  name: staticWebAppName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
  }
  properties: {
    buildProperties: {
      appLocation: '/src/webapp/liveops-dashboard'
      apiLocation: '/src/webapp/liveops-dashboard/api'
      outputLocation: 'dist'
    }
    stagingEnvironmentPolicy: 'Enabled'
    allowConfigFileUpdates: true
    enterpriseGradeCdnStatus: 'Enabled'
  }
}

// ============================================================================
// Web PubSub (Real-time updates)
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
    publicNetworkAccess: 'Enabled'
    networkACLs: {
      defaultAction: 'Allow'
    }
  }
}

// Web PubSub Hub
resource qoeUpdatesHub 'Microsoft.SignalRService/webPubSub/hubs@2023-08-01-preview' = {
  parent: webPubSub
  name: 'qoe-updates'
  properties: {
    anonymousConnectPolicy: 'allow'
  }
}

// ============================================================================
// Outputs
// ============================================================================

output staticWebAppUrl string = 'https://${staticWebApp.properties.defaultHostname}'
output staticWebAppId string = staticWebApp.id
output webPubSubEndpoint string = 'https://${webPubSub.properties.hostName}'
output webPubSubId string = webPubSub.id
