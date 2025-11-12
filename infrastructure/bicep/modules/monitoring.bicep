// ============================================================================
// Monitoring Module - Application Insights, Log Analytics, Alerts
// ============================================================================

@description('Azure region for resources')
param location string

@description('Project prefix for naming')
param projectPrefix string

@description('Environment (dev, staging, prod)')
param environment string

@description('Resource tags')
param tags object

@description('Admin email for alert notifications')
param adminEmail string

@description('Event Hub Namespace ID for monitoring')
param eventHubNamespaceId string

@description('ADX Cluster ID for monitoring')
param adxClusterId string

@description('Function App ID for monitoring')
param functionAppId string

// Variables
var logAnalyticsName = '${projectPrefix}-${environment}-law'
var appInsightsName = '${projectPrefix}-${environment}-appi'
var actionGroupName = '${projectPrefix}-${environment}-ag'

// ============================================================================
// Log Analytics Workspace
// ============================================================================
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
    workspaceCapping: {
      dailyQuotaGb: 10
    }
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
  }
}

// ============================================================================
// Application Insights
// ============================================================================
resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
    IngestionMode: 'LogAnalytics'
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
  }
}

// ============================================================================
// Action Group (for alerts)
// ============================================================================
resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: actionGroupName
  location: 'global'
  tags: tags
  properties: {
    groupShortName: 'LiveOps'
    enabled: true
    emailReceivers: [
      {
        name: 'Admin Email'
        emailAddress: adminEmail
        useCommonAlertSchema: true
      }
    ]
  }
}

// ============================================================================
// Alert Rules
// ============================================================================

// Alert: QoE Degradation
resource qoeDegradationAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'qoe-degradation-alert'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert when average QoE score drops below 60'
    severity: 2
    enabled: true
    scopes: [
      appInsights.id
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'QoE Score'
          metricName: 'qoe_score'
          metricNamespace: 'Azure.ApplicationInsights'
          operator: 'LessThan'
          threshold: 60
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
}

// Alert: Event Hubs Throttling
resource eventHubThrottlingAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'eventhub-throttling-alert'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert when Event Hubs is throttling requests'
    severity: 1
    enabled: true
    scopes: [
      eventHubNamespaceId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Throttled Requests'
          metricName: 'ThrottledRequests'
          operator: 'GreaterThan'
          threshold: 100
          timeAggregation: 'Total'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
}

// Alert: Function Failures
resource functionFailureAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'function-failure-alert'
  location: 'global'
  tags: tags
  properties: {
    description: 'Alert when Function failure rate exceeds 5%'
    severity: 2
    enabled: true
    scopes: [
      functionAppId
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Function Failures'
          metricName: 'FunctionExecutionFailureRate'
          operator: 'GreaterThan'
          threshold: 5
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroup.id
      }
    ]
  }
}

// ============================================================================
// Outputs
// ============================================================================

output logAnalyticsWorkspaceId string = logAnalytics.id
output logAnalyticsWorkspaceName string = logAnalytics.name
output applicationInsightsId string = appInsights.id
output applicationInsightsName string = appInsights.name
output applicationInsightsInstrumentationKey string = appInsights.properties.InstrumentationKey
output applicationInsightsConnectionString string = appInsights.properties.ConnectionString
output actionGroupId string = actionGroup.id
output grafanaEndpoint string = 'https://portal.azure.com' // Placeholder for Grafana
