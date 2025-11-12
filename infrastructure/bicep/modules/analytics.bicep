// ============================================================================
// Analytics Module - ADX, ADLS Gen2, Synapse, Databricks, Stream Analytics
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

@description('Virtual Network ID')
param vnetId string = ''

@description('Private Endpoint Subnet ID')
param privateEndpointSubnetId string = ''

@description('Enable private endpoints')
param enablePrivateEndpoints bool

@description('Event Hub Namespace ID for data ingestion')
param eventHubNamespaceId string

// Variables
var adxClusterName = '${projectPrefix}${environment}adx${uniqueString(resourceGroup().id)}'
var streamAnalyticsJobName = '${projectPrefix}-${environment}-asa-qoe'
var synapseWorkspaceName = '${projectPrefix}${environment}synapse${uniqueString(resourceGroup().id)}'

// ============================================================================
// Azure Data Explorer (ADX) Cluster
// ============================================================================
resource adxCluster 'Microsoft.Kusto/clusters@2023-08-15' = {
  name: adxClusterName
  location: location
  tags: tags
  sku: {
    name: 'Standard_D14_v2'
    tier: 'Standard'
    capacity: 2  // Autoscale to 12
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    enableStreamingIngest: true
    enableAutoStop: false
    optimizedAutoscale: {
      version: 1
      isEnabled: true
      minimum: 2
      maximum: 12
    }
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    enableDiskEncryption: true
    enableDoubleEncryption: false
  }
  zones: enableZoneRedundancy ? ['1', '2', '3'] : []
}

// ADX Database: PlayerTelemetry
resource adxDatabaseTelemetry 'Microsoft.Kusto/clusters/databases@2023-08-15' = {
  parent: adxCluster
  name: 'PlayerTelemetry'
  location: location
  kind: 'ReadWrite'
  properties: {
    softDeletePeriod: 'P90D'  // 90 days retention
    hotCachePeriod: 'P30D'    // 30 days hot cache
  }
}

// ADX Table: PlayerSessions (raw telemetry with QoE)
resource adxTablePlayerSessions 'Microsoft.Kusto/clusters/databases/scripts@2023-08-15' = {
  parent: adxDatabaseTelemetry
  name: 'create-player-sessions-table'
  properties: {
    scriptContent: '''
      .create-merge table PlayerSessions (
        Timestamp: datetime,
        PlayerId: string,
        SessionId: string,
        Region: string,
        Country: string,
        City: string,
        ISP: string,
        DeviceType: string,
        OSVersion: string,
        GPUModel: string,
        GameVersion: string,
        QoEScore: real,
        Latency: real,
        Jitter: real,
        PacketLoss: real,
        FPS: real,
        CPUUsage: real,
        GPUUsage: real,
        MemoryUsage: long,
        CrashCount: int,
        DisconnectCount: int,
        MatchesPlayed: int,
        ProcessedTimestamp: datetime
      )
      
      .alter table PlayerSessions policy update @'[{"IsEnabled": true, "Source": "PlayerSessions", "Query": "PlayerSessions", "IsTransactional": true, "PropagateIngestionProperties": false}]'
      
      .alter table PlayerSessions policy partitioning @'{"PartitionKeys":[{"ColumnName":"Timestamp","Kind":"UniformRange","Properties":{"RangeSize":"1.00:00:00"}}]}'
      
      .create table PlayerSessions ingestion json mapping 'PlayerSessionsMapping' @'[
        {"column":"Timestamp","path":"$.Timestamp","datatype":"datetime"},
        {"column":"PlayerId","path":"$.PlayerId","datatype":"string"},
        {"column":"SessionId","path":"$.SessionId","datatype":"string"},
        {"column":"Region","path":"$.Region","datatype":"string"},
        {"column":"Country","path":"$.Country","datatype":"string"},
        {"column":"City","path":"$.City","datatype":"string"},
        {"column":"ISP","path":"$.ISP","datatype":"string"},
        {"column":"DeviceType","path":"$.DeviceType","datatype":"string"},
        {"column":"OSVersion","path":"$.OSVersion","datatype":"string"},
        {"column":"GPUModel","path":"$.GPUModel","datatype":"string"},
        {"column":"GameVersion","path":"$.GameVersion","datatype":"string"},
        {"column":"QoEScore","path":"$.QoEScore","datatype":"real"},
        {"column":"Latency","path":"$.Latency","datatype":"real"},
        {"column":"Jitter","path":"$.Jitter","datatype":"real"},
        {"column":"PacketLoss","path":"$.PacketLoss","datatype":"real"},
        {"column":"FPS","path":"$.FPS","datatype":"real"},
        {"column":"CPUUsage","path":"$.CPUUsage","datatype":"real"},
        {"column":"GPUUsage","path":"$.GPUUsage","datatype":"real"},
        {"column":"MemoryUsage","path":"$.MemoryUsage","datatype":"long"},
        {"column":"CrashCount","path":"$.CrashCount","datatype":"int"},
        {"column":"DisconnectCount","path":"$.DisconnectCount","datatype":"int"},
        {"column":"MatchesPlayed","path":"$.MatchesPlayed","datatype":"int"},
        {"column":"ProcessedTimestamp","path":"$.ProcessedTimestamp","datatype":"datetime"}
      ]'
    '''
    continueOnErrors: false
    forceUpdateTag: 'v1'
  }
}

// ADX Table: QoEByRegion (1-minute aggregates)
resource adxTableQoEByRegion 'Microsoft.Kusto/clusters/databases/scripts@2023-08-15' = {
  parent: adxDatabaseTelemetry
  name: 'create-qoe-by-region-table'
  properties: {
    scriptContent: '''
      .create-merge table QoEByRegion (
        WindowEnd: datetime,
        Region: string,
        DeviceType: string,
        SessionCount: long,
        AvgQoE: real,
        P50QoE: real,
        P95QoE: real,
        P99QoE: real,
        AvgLatency: real,
        AvgPacketLoss: real,
        AvgFPS: real
      )
      
      .alter table QoEByRegion policy partitioning @'{"PartitionKeys":[{"ColumnName":"WindowEnd","Kind":"UniformRange","Properties":{"RangeSize":"1.00:00:00"}}]}'
    '''
    continueOnErrors: false
    forceUpdateTag: 'v1'
  }
  dependsOn: [
    adxTablePlayerSessions
  ]
}

// Event Hubs Data Connection to ADX
resource adxDataConnection 'Microsoft.Kusto/clusters/databases/dataConnections@2023-08-15' = {
  parent: adxDatabaseTelemetry
  name: 'player-telemetry-connection'
  location: location
  kind: 'EventHub'
  properties: {
    eventHubResourceId: '${eventHubNamespaceId}/eventhubs/player-telemetry'
    consumerGroup: 'adx-ingestion'
    tableName: 'PlayerSessions'
    mappingRuleName: 'PlayerSessionsMapping'
    dataFormat: 'JSON'
    compression: 'None'
  }
  dependsOn: [
    adxTablePlayerSessions
  ]
}

// ============================================================================
// Azure Stream Analytics (Real-time QoE aggregation)
// ============================================================================
resource streamAnalyticsJob 'Microsoft.StreamAnalytics/streamingjobs@2021-10-01-preview' = {
  name: streamAnalyticsJobName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    sku: {
      name: 'Standard'
    }
    outputErrorPolicy: 'Stop'
    eventsOutOfOrderPolicy: 'Adjust'
    eventsOutOfOrderMaxDelayInSeconds: 10
    eventsLateArrivalMaxDelayInSeconds: 5
    dataLocale: 'en-US'
    compatibilityLevel: '1.2'
    contentStoragePolicy: 'SystemAccount'
    jobType: 'Cloud'
    transformation: {
      name: 'QoEAggregation'
      properties: {
        streamingUnits: 12
        query: '''
          -- Input from Event Hubs
          WITH TelemetryWithQoE AS (
              SELECT
                  PlayerId,
                  SessionId,
                  Region,
                  DeviceType,
                  Timestamp,
                  QoEScore,
                  Latency,
                  Jitter,
                  PacketLoss,
                  FPS
              FROM
                  [EventHubInput] TIMESTAMP BY Timestamp
          )
          
          -- 1-minute aggregates by region and device
          SELECT
              System.Timestamp() AS WindowEnd,
              Region,
              DeviceType,
              COUNT(*) AS SessionCount,
              AVG(QoEScore) AS AvgQoE,
              PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY QoEScore) AS P50QoE,
              PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY QoEScore) AS P95QoE,
              PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY QoEScore) AS P99QoE,
              AVG(Latency) AS AvgLatency,
              AVG(PacketLoss) AS AvgPacketLoss,
              AVG(FPS) AS AvgFPS
          INTO
              [ADXOutput]
          FROM
              TelemetryWithQoE
          GROUP BY
              Region,
              DeviceType,
              TumblingWindow(minute, 1)
          
          -- Anomaly detection on QoE
          SELECT
              System.Timestamp() AS Timestamp,
              Region,
              DeviceType,
              AVG(QoEScore) AS AvgQoE,
              AnomalyDetection_SpikeAndDip(AVG(QoEScore), 95, 120, 'spikesanddips') 
                  OVER (PARTITION BY Region LIMIT DURATION(hour, 1)) AS QoEAnomaly
          INTO
              [EventGridOutput]
          FROM
              TelemetryWithQoE
          GROUP BY
              Region,
              DeviceType,
              SlidingWindow(minute, 5)
          HAVING
              QoEAnomaly.IsAnomaly = 1
        '''
      }
    }
  }
}

// ============================================================================
// Azure Synapse Analytics Workspace
// ============================================================================
resource synapseWorkspace 'Microsoft.Synapse/workspaces@2021-06-01' = {
  name: synapseWorkspaceName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    defaultDataLakeStorage: {
      accountUrl: 'https://${projectPrefix}${environment}dls.dfs.core.windows.net'
      filesystem: 'synapse'
    }
    sqlAdministratorLogin: 'sqladmin'
    sqlAdministratorLoginPassword: '@Microsoft.KeyVault(SecretUri=${reference(keyVaultName).vaultUri}secrets/synapse-sql-admin-password)'
    managedResourceGroupName: '${projectPrefix}-${environment}-synapse-managed-rg'
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
  }
}

// Synapse Spark Pool
resource synapseSparkPool 'Microsoft.Synapse/workspaces/bigDataPools@2021-06-01' = {
  parent: synapseWorkspace
  name: 'sparkpool'
  location: location
  properties: {
    nodeCount: 3
    nodeSizeFamily: 'MemoryOptimized'
    nodeSize: 'Medium'
    autoScale: {
      enabled: true
      minNodeCount: 3
      maxNodeCount: 10
    }
    autoPause: {
      enabled: true
      delayInMinutes: 15
    }
    sparkVersion: '3.4'
    dynamicExecutorAllocation: {
      enabled: true
    }
  }
}

// ============================================================================
// RBAC Assignments
// ============================================================================

// Grant ADX access to Event Hubs
resource adxEventHubRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: resourceGroup()
  name: guid(adxCluster.id, eventHubNamespaceId, 'Azure Event Hubs Data Receiver')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'a638d3c7-ab3a-418d-83e6-5f17a39d4fde') // Azure Event Hubs Data Receiver
    principalId: adxCluster.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// Outputs
// ============================================================================

output adxClusterId string = adxCluster.id
output adxClusterUri string = adxCluster.properties.uri
output adxClusterName string = adxCluster.name
output adxDatabaseName string = adxDatabaseTelemetry.name
output dataLakeStorageId string = synapseWorkspace.properties.defaultDataLakeStorage.accountUrl
output dataLakeStorageEndpoint string = synapseWorkspace.properties.defaultDataLakeStorage.accountUrl
output synapseWorkspaceUrl string = synapseWorkspace.properties.connectivityEndpoints.web
output streamAnalyticsJobName string = streamAnalyticsJob.name
