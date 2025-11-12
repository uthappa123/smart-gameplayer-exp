// ============================================================================
// Networking Module - VNet, Subnets, NSGs, Private Endpoints
// ============================================================================

@description('Azure region for resources')
param location string

@description('Project prefix for naming')
param projectPrefix string

@description('Environment (dev, staging, prod)')
param environment string

@description('Resource tags')
param tags object

@description('Enable private endpoints')
param enablePrivateEndpoints bool

// Variables
var vnetName = '${projectPrefix}-${environment}-vnet'
var nsgName = '${projectPrefix}-${environment}-nsg'

// ============================================================================
// Network Security Group
// ============================================================================
resource nsg 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: nsgName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowHTTPSInbound'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: 'VirtualNetwork'
        }
      }
      {
        name: 'AllowAzureLoadBalancerInbound'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          destinationAddressPrefix: '*'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          priority: 4096
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

// ============================================================================
// Virtual Network
// ============================================================================
resource vnet 'Microsoft.Network/virtualNetworks@2023-09-01' = if (enablePrivateEndpoints) {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'functions-subnet'
        properties: {
          addressPrefix: '10.0.1.0/24'
          networkSecurityGroup: {
            id: nsg.id
          }
          delegations: [
            {
              name: 'Microsoft.Web.serverFarms'
              properties: {
                serviceName: 'Microsoft.Web/serverFarms'
              }
            }
          ]
        }
      }
      {
        name: 'aks-subnet'
        properties: {
          addressPrefix: '10.0.2.0/23'
          networkSecurityGroup: {
            id: nsg.id
          }
        }
      }
      {
        name: 'private-endpoint-subnet'
        properties: {
          addressPrefix: '10.0.4.0/24'
          privateEndpointNetworkPolicies: 'Disabled'
          privateLinkServiceNetworkPolicies: 'Disabled'
        }
      }
      {
        name: 'databricks-public-subnet'
        properties: {
          addressPrefix: '10.0.5.0/24'
          delegations: [
            {
              name: 'Microsoft.Databricks.workspaces'
              properties: {
                serviceName: 'Microsoft.Databricks/workspaces'
              }
            }
          ]
        }
      }
      {
        name: 'databricks-private-subnet'
        properties: {
          addressPrefix: '10.0.6.0/24'
          delegations: [
            {
              name: 'Microsoft.Databricks.workspaces'
              properties: {
                serviceName: 'Microsoft.Databricks/workspaces'
              }
            }
          ]
        }
      }
    ]
  }
}

// ============================================================================
// Outputs
// ============================================================================

output vnetId string = enablePrivateEndpoints ? vnet.id : ''
output vnetName string = enablePrivateEndpoints ? vnet.name : ''
output functionsSubnetId string = enablePrivateEndpoints ? '${vnet.id}/subnets/functions-subnet' : ''
output aksSubnetId string = enablePrivateEndpoints ? '${vnet.id}/subnets/aks-subnet' : ''
output privateEndpointSubnetId string = enablePrivateEndpoints ? '${vnet.id}/subnets/private-endpoint-subnet' : ''
output databricksPublicSubnetName string = enablePrivateEndpoints ? 'databricks-public-subnet' : ''
output databricksPrivateSubnetName string = enablePrivateEndpoints ? 'databricks-private-subnet' : ''
