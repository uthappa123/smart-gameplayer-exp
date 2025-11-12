// ============================================================================
// Automation Module - Event Grid, Logic Apps, Workflow Orchestration
// ============================================================================

@description('Azure region for resources')
param location string

@description('Project prefix for naming')
param projectPrefix string

@description('Environment (dev, staging, prod)')
param environment string

@description('Resource tags')
param tags object

@description('Event Hub Namespace ID')
param eventHubNamespaceId string

@description('Log Analytics Workspace ID')
param logAnalyticsWorkspaceId string

@description('Admin email for notifications')
param adminEmail string

// Variables
var eventGridTopicName = '${projectPrefix}-${environment}-egt'
var logicAppName = '${projectPrefix}-${environment}-la-qoe-alert'

// ============================================================================
// Event Grid System Topic (for QoE Anomalies)
// ============================================================================
resource eventGridTopic 'Microsoft.EventGrid/systemTopics@2023-12-15-preview' = {
  name: eventGridTopicName
  location: location
  tags: tags
  properties: {
    source: eventHubNamespaceId
    topicType: 'Microsoft.EventHub.Namespaces'
  }
}

// ============================================================================
// Logic App - QoE Degradation Response
// ============================================================================
resource qoeAlertLogicApp 'Microsoft.Logic/workflows@2019-05-01' = {
  name: logicAppName
  location: location
  tags: tags
  properties: {
    state: 'Enabled'
    definition: {
      '$schema': 'https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#'
      contentVersion: '1.0.0.0'
      triggers: {
        manual: {
          type: 'Request'
          kind: 'Http'
          inputs: {
            schema: {
              type: 'object'
              properties: {
                region: { type: 'string' }
                currentQoE: { type: 'number' }
                baseline: { type: 'number' }
                playerCount: { type: 'number' }
              }
            }
          }
        }
      }
      actions: {
        Send_Email: {
          type: 'ApiConnection'
          inputs: {
            host: {
              connection: {
                name: '@parameters(\'$connections\')[\'office365\'][\'connectionId\']'
              }
            }
            method: 'post'
            path: '/v2/Mail'
            body: {
              To: adminEmail
              Subject: 'QoE Degradation Alert - @{triggerBody()?[\'region\']}'
              Body: '<p>QoE degradation detected in region @{triggerBody()?[\'region\']}</p><ul><li>Current QoE: @{triggerBody()?[\'currentQoE\']}</li><li>Baseline: @{triggerBody()?[\'baseline\']}</li><li>Affected Players: @{triggerBody()?[\'playerCount\']}</li></ul>'
              Importance: 'High'
            }
          }
        }
      }
    }
  }
}

// ============================================================================
// Outputs
// ============================================================================

output eventGridTopicId string = eventGridTopic.id
output eventGridTopicEndpoint string = eventGridTopic.properties.metricResourceId
output logicAppId string = qoeAlertLogicApp.id
output logicAppCallbackUrl string = listCallbackUrl(resourceId('Microsoft.Logic/workflows/triggers', qoeAlertLogicApp.name, 'manual'), '2019-05-01').value
