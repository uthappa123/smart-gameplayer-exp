# Player Smart Monitoring & Experience Platform - Architecture

## Executive Summary

This document provides a comprehensive architectural overview of the Player Smart Monitoring & Experience Platform built on Azure. The platform delivers real-time player Quality of Experience (QoE) monitoring, predictive analytics, and automated operations for online gaming at global scale.

## Architecture Principles

1. **Cloud-Native**: Leverage Azure PaaS services for reduced operational overhead
2. **Scalability**: Linear horizontal scaling from thousands to millions of concurrent players
3. **Resilience**: Multi-region redundancy, circuit breakers, automatic failover
4. **Security**: Zero Trust, managed identities, private networking, encryption everywhere
5. **Observability**: Comprehensive telemetry, distributed tracing, custom metrics
6. **Cost Optimization**: Serverless where possible, autoscaling, tiered storage

## System Context Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         PLAYER SMART MONITORING PLATFORM                     │
│                                                                              │
│  ┌────────────┐    ┌──────────────┐    ┌────────────┐    ┌──────────────┐ │
│  │  Players   │───▶│  Ingestion   │───▶│ Analytics  │───▶│   Actions    │ │
│  │  (Clients) │    │   & Stream   │    │  & ML      │    │ & Automation │ │
│  └────────────┘    └──────────────┘    └────────────┘    └──────────────┘ │
│       │                    │                   │                  │         │
│       │                    │                   │                  │         │
│       ▼                    ▼                   ▼                  ▼         │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │              Storage & Data Lake (ADLS Gen2 + ADX)                 │    │
│  └────────────────────────────────────────────────────────────────────┘    │
│                                                                              │
│  ┌────────────────────────────────────────────────────────────────────┐    │
│  │    Observability (Azure Monitor, Application Insights, Power BI)   │    │
│  └────────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Detailed Architecture

### 1. Ingestion Layer

#### 1.1 Edge & Global Distribution

**Azure Front Door**
- **Purpose**: Global edge acceleration, WAF, DDoS protection
- **Configuration**:
  - WAF with OWASP ModSecurity Core Rule Set
  - Custom rules for gaming-specific attack patterns
  - Health probes with 30s intervals
  - Anycast routing to nearest regional APIM
- **Endpoints**:
  - `telemetry.gaming-platform.com` - Player telemetry ingestion
  - `ws.gaming-platform.com` - WebSocket connections (Web PubSub)

**Azure API Management (APIM)**
- **Purpose**: Regional API gateway, rate limiting, circuit breakers
- **Deployment**: Multi-region (US East, US West, EU West, Asia East, etc.)
- **Policies**:
  ```xml
  <policies>
      <inbound>
          <rate-limit calls="10000" renewal-period="60" />
          <quota calls="1000000" renewal-period="86400" />
          <circuit-breaker trip-threshold="10" trip-duration="60" />
          <validate-jwt /> <!-- Player authentication -->
          <set-backend-service /> <!-- Route to Event Hubs -->
      </inbound>
      <backend>
          <retry count="3" interval="2" />
      </backend>
  </policies>
  ```
- **Managed Identity**: For Event Hubs authentication

#### 1.2 Event Streaming

**Azure Event Hubs**
- **Purpose**: High-throughput event ingestion (Kafka-compatible)
- **Tier**: Premium or Dedicated
- **Configuration**:
  - Partitions: 32 (for high parallelism)
  - Throughput Units: Auto-inflate (10-40 TUs)
  - Retention: 7 days (Event Hubs), 90 days (Capture to ADLS)
  - Zone redundancy: Enabled
- **Event Hubs**:
  - `player-telemetry` - Game sessions, QoE metrics
  - `game-events` - In-game actions, achievements
  - `system-health` - Server health, network metrics
  - `chat-events` - Player chat for toxicity analysis
- **Capture**:
  - Format: Avro → Parquet (via Databricks)
  - Destination: ADLS Gen2 `raw/telemetry/{namespace}/{eventhub}/{yyyy}/{mm}/{dd}/{hh}/{mm}`
  - Interval: 5 minutes or 100 MB

**Azure Functions (Ingestion Processors)**
- **Purpose**: Event validation, enrichment, filtering
- **Hosting**: Premium Plan (always-on, VNet integration)
- **Functions**:
  1. **EventValidator**: Schema validation, data quality checks
  2. **EventEnricher**: GeoIP lookup, device fingerprinting, ISP enrichment
  3. **EventRouter**: Route to appropriate downstream sinks
- **Stack**: .NET 8 Isolated
- **Configuration**:
  - Max instances: 50 per region
  - Runtime: .NET 8 (isolated process)
  - Managed Identity for Event Hubs and Key Vault
  - Application Insights for distributed tracing

#### 1.3 Real-Time Communication

**Azure Web PubSub**
- **Purpose**: Real-time dashboard updates via WebSockets
- **Tier**: Standard
- **Configuration**:
  - Connections: 10,000 concurrent
  - Message size: 1 MB max
  - Event handlers: Azure Functions for pub/sub logic
- **Topics**:
  - `qoe-updates` - Live QoE score updates
  - `incident-alerts` - Critical alerts
  - `player-sessions` - Session lifecycle events

### 2. Stream Processing & Analytics

#### 2.1 Real-Time Stream Processing

**Azure Stream Analytics**
- **Purpose**: Real-time QoE scoring, aggregations, windowing
- **Streaming Units**: 12 SUs (auto-scale to 36)
- **Jobs**:
  
  **QoE Scoring Job**:
  ```sql
  -- Calculate QoE score from telemetry
  WITH TelemetryWithQoE AS (
      SELECT
          playerId,
          sessionId,
          region,
          deviceType,
          timestamp,
          latency,
          jitter,
          packetLoss,
          fps,
          -- QoE formula (weighted average, normalized 0-100)
          (
              (100 - CASE WHEN latency < 50 THEN 0 
                           WHEN latency < 100 THEN (latency - 50) / 2
                           ELSE 100 END) * 0.3 +
              (100 - LEAST(jitter * 2, 100)) * 0.2 +
              (100 - LEAST(packetLoss * 10, 100)) * 0.3 +
              (LEAST(fps / 60 * 100, 100)) * 0.2
          ) AS qoeScore,
          -- Categorize QoE
          CASE 
              WHEN qoeScore >= 80 THEN 'Excellent'
              WHEN qoeScore >= 60 THEN 'Good'
              WHEN qoeScore >= 40 THEN 'Fair'
              ELSE 'Poor'
          END AS qoeCategory
      FROM
          EventHubInput TIMESTAMP BY timestamp
  )
  
  -- Aggregate by region and time windows
  SELECT
      System.Timestamp() AS windowEnd,
      region,
      deviceType,
      COUNT(*) AS sessionCount,
      AVG(qoeScore) AS avgQoE,
      PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY qoeScore) AS p50QoE,
      PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY qoeScore) AS p95QoE,
      PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY qoeScore) AS p99QoE,
      AVG(latency) AS avgLatency,
      AVG(packetLoss) AS avgPacketLoss,
      AVG(fps) AS avgFps
  INTO
      ADXOutput
  FROM
      TelemetryWithQoE
  GROUP BY
      region,
      deviceType,
      TumblingWindow(minute, 1)
  
  -- Detect anomalies
  SELECT
      *,
      AnomalyDetection_SpikeAndDip(avgQoE, 95, 120, 'spikesanddips') 
          OVER (PARTITION BY region LIMIT DURATION(hour, 1)) AS qoeAnomaly
  INTO
      EventGridOutput
  FROM
      TelemetryWithQoE
  WHERE
      qoeAnomaly.IsAnomaly = 1
  ```

#### 2.2 Time-Series Analytics

**Azure Data Explorer (ADX)**
- **Purpose**: Low-latency KQL queries on massive time-series data
- **Tier**: Standard D14 v2 (or higher)
- **Configuration**:
  - Nodes: 6 (auto-scale to 12)
  - Cache: 30 days hot cache
  - Retention: 90 days total
  - Zone redundancy: Enabled
- **Databases**:
  - `PlayerTelemetry` - Raw and aggregated QoE data
  - `GameEvents` - In-game events and actions
  - `SystemMetrics` - Infrastructure health
- **Data Connection**: From Event Hubs (direct ingestion)
- **Tables**:
  ```kusto
  // Player sessions with QoE
  .create table PlayerSessions (
      Timestamp: datetime,
      PlayerId: string,
      SessionId: string,
      Region: string,
      ISP: string,
      DeviceType: string,
      OSVersion: string,
      GameVersion: string,
      QoEScore: real,
      Latency: real,
      Jitter: real,
      PacketLoss: real,
      FPS: real,
      CrashCount: int,
      DisconnectCount: int
  )
  
  // Aggregated QoE by region (1-minute rollup)
  .create table QoEByRegion (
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
  ```

- **Sample KQL Queries**:
  ```kusto
  // Top 10 regions with worst QoE in last hour
  QoEByRegion
  | where WindowEnd > ago(1h)
  | summarize AvgQoE = avg(AvgQoE) by Region
  | top 10 by AvgQoE asc
  
  // Detect QoE drops (> 20% degradation)
  QoEByRegion
  | where WindowEnd > ago(24h)
  | partition by Region (
      order by WindowEnd asc
      | extend PrevQoE = prev(AvgQoE, 1)
      | extend QoEDelta = (AvgQoE - PrevQoE) / PrevQoE * 100
      | where QoEDelta < -20
  )
  | project WindowEnd, Region, AvgQoE, PrevQoE, QoEDelta
  ```

#### 2.3 Batch Processing & Data Lake

**Azure Data Lake Storage Gen2 (ADLS)**
- **Purpose**: Medallion architecture for raw → curated data
- **Configuration**:
  - Hierarchical namespace: Enabled
  - Replication: GRS (geo-redundant)
  - Access tiers: Hot (bronze/silver), Cool (gold/archive)
  - Lifecycle management: Auto-tier to archive after 180 days
- **Folder Structure**:
  ```
  /data
    /bronze (raw)
      /telemetry/{yyyy}/{mm}/{dd}/{hh}/
      /events/{yyyy}/{mm}/{dd}/{hh}/
      /chat/{yyyy}/{mm}/{dd}/{hh}/
    /silver (cleaned, deduplicated)
      /player-sessions/
      /game-events/
      /chat-analyzed/
    /gold (aggregated, business-ready)
      /qoe-daily/
      /churn-features/
      /toxicity-trends/
  ```

**Azure Databricks**
- **Purpose**: ELT pipelines, feature engineering, ML training
- **Tier**: Premium (Unity Catalog, Delta Live Tables)
- **Cluster Configuration**:
  - Driver: Standard_DS4_v2
  - Workers: 4-16 (auto-scale) Standard_DS4_v2
  - Runtime: 14.3 LTS ML
- **Notebooks**:
  1. **Bronze → Silver**: Data quality, deduplication, schema enforcement
  2. **Silver → Gold**: Feature engineering, aggregations
  3. **ML Feature Store**: Feature pipelines for churn/anomaly models
- **Delta Live Tables**:
  ```python
  # Bronze to Silver: Clean player sessions
  @dlt.table(
      comment="Cleaned player sessions with QoE",
      table_properties={"quality": "silver"}
  )
  def player_sessions_silver():
      return (
          dlt.read_stream("player_sessions_bronze")
          .filter(col("playerId").isNotNull())
          .filter(col("qoeScore").between(0, 100))
          .dropDuplicates(["sessionId", "timestamp"])
          .withColumn("eventDate", to_date(col("timestamp")))
      )
  
  # Silver to Gold: Daily QoE aggregates
  @dlt.table(
      comment="Daily QoE aggregates by region and device",
      table_properties={"quality": "gold"}
  )
  def qoe_daily_gold():
      return (
          dlt.read("player_sessions_silver")
          .groupBy("eventDate", "region", "deviceType")
          .agg(
              count("*").alias("sessionCount"),
              avg("qoeScore").alias("avgQoE"),
              expr("percentile_approx(qoeScore, 0.5)").alias("p50QoE"),
              expr("percentile_approx(qoeScore, 0.95)").alias("p95QoE"),
              avg("latency").alias("avgLatency"),
              avg("packetLoss").alias("avgPacketLoss")
          )
      )
  ```

### 3. Machine Learning & AI

#### 3.1 Azure Machine Learning

**Workspace Configuration**
- **Purpose**: MLOps platform for churn, anomaly detection, skill models
- **Compute**:
  - Compute clusters: Standard_D4s_v3 (4-16 nodes, auto-scale)
  - Inference clusters: AKS Standard_D4s_v3 (3-10 nodes)
- **MLflow**: Model registry and experiment tracking
- **Model Monitoring**: Data drift, model performance tracking

**ML Pipelines**

**1. Churn Prediction Pipeline**
```yaml
# Azure ML Pipeline YAML
$schema: https://azuremlschemas.azureedge.net/latest/pipelineJob.schema.json
type: pipeline

display_name: Churn Prediction Training Pipeline
description: Train and deploy churn prediction model

compute: azureml:cpu-cluster

inputs:
  training_data:
    type: uri_folder
    path: azureml://datastores/workspaceblobstore/paths/gold/churn-features/

outputs:
  trained_model:
    type: mlflow_model

jobs:
  prep_data:
    type: command
    component: azureml:data_prep:1.0
    inputs:
      raw_data: ${{parent.inputs.training_data}}
    outputs:
      prepared_data:
        type: uri_folder
  
  train_model:
    type: command
    component: azureml:churn_training:1.0
    inputs:
      training_data: ${{parent.jobs.prep_data.outputs.prepared_data}}
    outputs:
      model: ${{parent.outputs.trained_model}}
  
  evaluate_model:
    type: command
    component: azureml:model_evaluation:1.0
    inputs:
      model: ${{parent.jobs.train_model.outputs.model}}
      test_data: ${{parent.jobs.prep_data.outputs.prepared_data}}
  
  register_model:
    type: command
    component: azureml:model_registration:1.0
    inputs:
      model: ${{parent.jobs.train_model.outputs.model}}
      evaluation_results: ${{parent.jobs.evaluate_model.outputs.metrics}}
```

**Churn Model Features**:
- Player tenure (days since first session)
- Session frequency (7d, 14d, 30d rolling windows)
- Average session duration (trending)
- QoE score trend (improving/degrading)
- Achievement completion rate
- Social engagement (friends, guilds)
- Spend patterns (ARPU, last purchase days ago)
- Device changes (platform switching)

**2. Anomaly Detection Pipeline**
```python
# Azure ML SDK v2 - Anomaly Detection
from azure.ai.ml import MLClient, command, Input, Output
from azure.ai.ml.entities import AmlCompute
from azure.identity import DefaultAzureCredential

ml_client = MLClient(
    DefaultAzureCredential(),
    subscription_id="<sub-id>",
    resource_group_name="rg-gaming-ml",
    workspace_name="mlw-gaming-analytics"
)

# Anomaly detection job using ADX data
anomaly_job = command(
    code="./src/ml/anomaly-detection",
    command="python train_anomaly_model.py \
             --data-source ${{inputs.adx_connection}} \
             --lookback-days 30 \
             --output-model ${{outputs.model}}",
    inputs={
        "adx_connection": Input(type="uri_folder", path="azureml://datastores/adx/")
    },
    outputs={
        "model": Output(type="mlflow_model")
    },
    environment="azureml:anomaly-detection-env:1",
    compute="cpu-cluster",
    display_name="Anomaly Detection Training"
)

ml_client.jobs.create_or_update(anomaly_job)
```

**Anomaly Detection Models**:
- QoE degradation (regional, ISP-level)
- Server health anomalies (CPU, memory, network)
- Matchmaking imbalance detection
- Revenue anomalies (sudden drops/spikes)

#### 3.2 Azure OpenAI

**Purpose**: LLM-powered insights and support automation

**Deployments**:
- **gpt-4o** (for complex analysis):
  - Incident root cause analysis
  - Executive summaries
  - Complex support queries
  - Capacity: 100K TPM
  
- **gpt-4o-mini** (for high-volume tasks):
  - Support ticket auto-categorization
  - Player query responses
  - Capacity: 500K TPM

**Use Cases**:

1. **Incident Summarization**:
   ```python
   # Generate incident summary from ADX data
   system_prompt = """You are an SRE assistant for a gaming platform.
   Summarize the incident with:
   - Impact (affected regions, player count, QoE degradation %)
   - Timeline (start, peak, resolution)
   - Root cause (if known)
   - Recommended actions
   Keep it concise (max 200 words)."""
   
   user_prompt = f"""Incident data:
   {adx_incident_data}
   
   Generate a summary for the LiveOps team."""
   
   response = openai_client.chat.completions.create(
       model="gpt-4o",
       messages=[
           {"role": "system", "content": system_prompt},
           {"role": "user", "content": user_prompt}
       ]
   )
   ```

2. **Player Support Assist**:
   ```python
   # Auto-generate support response suggestions
   system_prompt = """You are a helpful gaming support assistant.
   Based on the player's issue and their session diagnostics,
   provide troubleshooting steps in friendly, simple language."""
   
   user_prompt = f"""Player issue: {player_ticket.description}
   
   Session diagnostics:
   - QoE Score: {session.qoe_score}/100
   - Latency: {session.latency}ms (spike to {session.max_latency}ms)
   - Packet loss: {session.packet_loss}%
   - Device: {session.device_type}
   - ISP: {session.isp}
   
   Suggest troubleshooting steps."""
   ```

#### 3.3 Azure AI Content Safety

**Purpose**: Toxicity detection in chat and voice

**Configuration**:
- **Endpoint**: Multi-region (US, EU, Asia)
- **Categories**: Hate, Self-Harm, Sexual, Violence
- **Thresholds**: Custom per-category (stricter for voice)

**Integration**:
```python
from azure.ai.contentsafety import ContentSafetyClient
from azure.core.credentials import AzureKeyCredential

# Analyze chat message for toxicity
client = ContentSafetyClient(
    endpoint="https://gaming-content-safety.cognitiveservices.azure.com",
    credential=AzureKeyCredential(key_vault.get_secret("content-safety-key"))
)

result = client.analyze_text(
    text=chat_message.content,
    categories=["Hate", "SelfHarm", "Sexual", "Violence"],
    output_type="FourSeverityLevels"
)

# Store results in ADX for trend analysis
if any(score.severity > 2 for score in result.categories_analysis):
    log_toxicity_event(
        player_id=chat_message.player_id,
        severity=max(score.severity for score in result.categories_analysis),
        categories=[c.category for c in result.categories_analysis if c.severity > 2]
    )
```

### 4. Activation & Orchestration

#### 4.1 Event-Driven Automation

**Azure Event Grid**
- **Purpose**: Route state changes to appropriate handlers
- **System Topics**:
  - `qoe-anomaly-detected`
  - `churn-risk-high`
  - `toxicity-threshold-exceeded`
  - `server-health-degraded`
  - `cost-threshold-exceeded`

**Azure Logic Apps**
- **Purpose**: Workflow automation for incident response

**Workflow Example: QoE Degradation Alert**
```json
{
  "definition": {
    "$schema": "https://schema.management.azure.com/schemas/2016-06-01/workflowdefinition.json#",
    "triggers": {
      "When_QoE_Anomaly_Detected": {
        "type": "EventGridTrigger",
        "inputs": {
          "eventGridSubscription": {
            "topicName": "qoe-anomaly-detected"
          }
        }
      }
    },
    "actions": {
      "Query_ADX_For_Details": {
        "type": "Http",
        "inputs": {
          "method": "POST",
          "uri": "https://gaming-adx.eastus.kusto.windows.net/v1/rest/query",
          "body": {
            "db": "PlayerTelemetry",
            "csl": "QoEByRegion | where Region == '@{triggerBody()?['data']?['region']}' | where WindowEnd > ago(1h)"
          }
        }
      },
      "Generate_Summary_With_OpenAI": {
        "type": "Http",
        "inputs": {
          "method": "POST",
          "uri": "https://gaming-openai.openai.azure.com/openai/deployments/gpt-4o/chat/completions?api-version=2024-02-01",
          "body": {
            "messages": [
              {
                "role": "system",
                "content": "Summarize this QoE incident for the LiveOps team."
              },
              {
                "role": "user",
                "content": "@{body('Query_ADX_For_Details')}"
              }
            ]
          }
        }
      },
      "Create_DevOps_Ticket": {
        "type": "Http",
        "inputs": {
          "method": "POST",
          "uri": "https://dev.azure.com/{org}/{project}/_apis/wit/workitems/$Task?api-version=7.0",
          "body": {
            "fields": {
              "System.Title": "QoE Degradation - @{triggerBody()?['data']?['region']}",
              "System.Description": "@{body('Generate_Summary_With_OpenAI')}",
              "System.Tags": "QoE;Incident;Auto-Generated",
              "Microsoft.VSTS.Common.Priority": 1
            }
          }
        }
      },
      "Send_Teams_Notification": {
        "type": "Http",
        "inputs": {
          "method": "POST",
          "uri": "<teams-webhook-url>",
          "body": {
            "@type": "MessageCard",
            "title": "🚨 QoE Degradation Alert",
            "summary": "QoE degradation detected in @{triggerBody()?['data']?['region']}",
            "sections": [
              {
                "activityTitle": "Region: @{triggerBody()?['data']?['region']}",
                "facts": [
                  {"name": "Current QoE", "value": "@{triggerBody()?['data']?['currentQoE']}"},
                  {"name": "Baseline", "value": "@{triggerBody()?['data']?['baseline']}"},
                  {"name": "Affected Players", "value": "@{triggerBody()?['data']?['playerCount']}"}
                ]
              }
            ]
          }
        }
      }
    }
  }
}
```

#### 4.2 Autoscaling

**AKS Horizontal Pod Autoscaler (HPA)**
```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: ml-inference-hpa
  namespace: gaming-ml
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: churn-inference-api
  minReplicas: 3
  maxReplicas: 20
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  - type: Pods
    pods:
      metric:
        name: http_requests_per_second
      target:
        type: AverageValue
        averageValue: "1000"
  behavior:
    scaleUp:
      stabilizationWindowSeconds: 60
      policies:
      - type: Percent
        value: 50
        periodSeconds: 60
    scaleDown:
      stabilizationWindowSeconds: 300
      policies:
      - type: Pods
        value: 1
        periodSeconds: 120
```

**VMSS Autoscale (for game servers)**
```json
{
  "profiles": [
    {
      "name": "Auto scale based on QoE",
      "capacity": {
        "minimum": "10",
        "maximum": "100",
        "default": "20"
      },
      "rules": [
        {
          "metricTrigger": {
            "metricName": "QoEScore",
            "metricResourceId": "/subscriptions/.../providers/Microsoft.Insights/components/gaming-appinsights",
            "timeGrain": "PT1M",
            "statistic": "Average",
            "timeWindow": "PT5M",
            "timeAggregation": "Average",
            "operator": "LessThan",
            "threshold": 60
          },
          "scaleAction": {
            "direction": "Increase",
            "type": "ChangeCount",
            "value": "2",
            "cooldown": "PT5M"
          }
        }
      ]
    }
  ]
}
```

### 5. Observability & Monitoring

#### 5.1 Azure Monitor

**Application Insights**
- **SDK**: OpenTelemetry (OTLP)
- **Custom Metrics**:
  - `qoe_score` (by region, device, ISP)
  - `churn_risk` (by cohort)
  - `toxicity_incidents_per_hour`
  - `ml_inference_latency`
  - `event_ingestion_rate`
- **Distributed Tracing**: End-to-end request correlation
- **Availability Tests**: Synthetic monitoring from 10 global locations

**Log Analytics Workspace**
- **Purpose**: Centralized log aggregation
- **Retention**: 90 days (hot), 2 years (archive)
- **Workbooks**: Pre-built dashboards for SRE, gameplay, support

**Alert Rules**
```kusto
// Alert: QoE degradation > 15% for > 5 minutes
customMetrics
| where name == "qoe_score"
| where timestamp > ago(10m)
| summarize 
    CurrentQoE = avg(value),
    Baseline = avgif(value, timestamp < ago(1h) and timestamp > ago(2h))
    by region
| where (Baseline - CurrentQoE) / Baseline > 0.15
| project region, CurrentQoE, Baseline, Degradation = (Baseline - CurrentQoE) / Baseline * 100
```

#### 5.2 Power BI

**Executive Dashboards**
- **Data Sources**: Azure Data Explorer, Azure SQL, Synapse
- **Refresh**: Real-time (DirectQuery to ADX)
- **Reports**:
  1. **Executive Scorecard**: KPIs (DAU, MAU, ARPU, QoE, Churn)
  2. **Regional Health**: Map visualization with QoE heatmap
  3. **Release Impact**: Pre/post release QoE comparison
  4. **Cost Efficiency**: Azure cost vs. player growth

**Embedded Analytics**
- Power BI Embedded in LiveOps dashboard
- Row-level security for multi-tenant access

### 6. Security & Governance

#### 6.1 Identity & Access Management

**Microsoft Entra ID**
- **Internal Users**: SSO via Entra ID
- **RBAC Roles**:
  - `Gaming Platform Admin` - Full access
  - `LiveOps Engineer` - Read/write to monitoring, alerts
  - `Data Scientist` - Read access to ADX, ML workspace
  - `Player Support` - Read access to player sessions

**Microsoft Entra ID B2C**
- **Player Authentication**: Social (Xbox Live, PSN, Steam) + email
- **Custom Policies**: Age verification, parental consent
- **Token Claims**: Player ID, region, entitlements

#### 6.2 Network Security

**Azure Private Link**
- All PaaS services (Event Hubs, ADX, Storage, Key Vault) accessed via private endpoints
- VNet integration for Azure Functions and AKS

**Network Security Groups (NSGs)**
```json
{
  "securityRules": [
    {
      "name": "AllowHTTPSInbound",
      "properties": {
        "protocol": "Tcp",
        "sourcePortRange": "*",
        "destinationPortRange": "443",
        "sourceAddressPrefix": "Internet",
        "destinationAddressPrefix": "VirtualNetwork",
        "access": "Allow",
        "priority": 100,
        "direction": "Inbound"
      }
    },
    {
      "name": "DenyAllOtherInbound",
      "properties": {
        "protocol": "*",
        "sourcePortRange": "*",
        "destinationPortRange": "*",
        "sourceAddressPrefix": "*",
        "destinationAddressPrefix": "*",
        "access": "Deny",
        "priority": 4096,
        "direction": "Inbound"
      }
    }
  ]
}
```

#### 6.3 Data Governance

**Microsoft Purview**
- **Data Catalog**: Auto-discovery of ADLS, ADX, SQL
- **Data Lineage**: Track data from ingestion → gold layer
- **Data Classification**: PII detection and tagging
- **Access Policies**: Attribute-based access control (ABAC)

**Encryption**
- **At Rest**: All storage encrypted with customer-managed keys (CMK) in Key Vault
- **In Transit**: TLS 1.3 enforced everywhere
- **Key Rotation**: Automatic 90-day rotation

## Non-Functional Requirements

### Scalability
- **Target**: 10M concurrent players, 100K events/sec per region
- **Horizontal Scaling**: All services support linear scale-out
- **Global Distribution**: 8 Azure regions (US East, US West, EU West, EU North, Asia East, Asia Southeast, Australia East, Brazil South)

### Availability
- **SLA Target**: 99.95% uptime
- **Multi-Region**: Active-active deployment
- **Disaster Recovery**: RPO < 15 minutes, RTO < 1 hour
- **Zone Redundancy**: All mission-critical services

### Performance
- **Ingestion Latency**: < 500ms (p95) from client to Event Hubs
- **Query Latency**: < 2 seconds (p95) for ADX queries
- **Dashboard Updates**: < 1 second (WebSocket push)
- **ML Inference**: < 100ms (p95) for churn/anomaly scoring

### Security
- **Zero Trust**: All service-to-service communication via managed identity
- **Least Privilege**: RBAC at resource level
- **Data Protection**: Encryption everywhere, no PII in logs
- **Compliance**: GDPR, CCPA, SOC 2 Type II

### Cost Optimization
- **Storage Tiering**: Auto-archive to Cool/Archive after 30/90 days
- **Serverless Where Possible**: Functions, Synapse Serverless, ADX auto-pause
- **Reserved Instances**: 3-year RI for baseline AKS, ADX
- **Target**: < $0.50 per MAU at 1M MAU scale

## Deployment Regions

| Region | Services | Purpose |
|--------|----------|---------|
| **East US** | All | Primary, US players |
| **West US** | All | Secondary, US players |
| **West Europe** | All | Primary, EU players |
| **North Europe** | All | Secondary, EU players |
| **East Asia** | All | Primary, Asia players |
| **Southeast Asia** | All | Secondary, Asia players |
| **Australia East** | Ingestion, ADX | Australia/Oceania players |
| **Brazil South** | Ingestion, ADX | South America players |

## Disaster Recovery

**Backup Strategy**:
- **Event Hubs**: GRS replication (automatic)
- **ADLS Gen2**: GRS replication (automatic)
- **ADX**: Continuous export to ADLS (every 5 minutes)
- **Azure SQL**: Geo-replicated to paired region
- **Configuration**: ARM templates in Git, deployed via IaC

**Failover Procedures**:
1. **Regional Outage**: Azure Front Door auto-routes to healthy region
2. **Data Recovery**: Restore from ADLS GRS replica
3. **State Recovery**: Replay events from Event Hubs (7-day retention)

## Cost Estimation (1M MAU)

| Service | Configuration | Monthly Cost (USD) |
|---------|---------------|-------------------|
| Event Hubs Premium | 8 PUs, 8 regions | $12,800 |
| Azure Functions Premium | 50 instances avg | $7,500 |
| Azure Data Explorer | 6 x D14 v2, 8 regions | $32,000 |
| ADLS Gen2 | 500 TB (tiered) | $8,000 |
| Azure Databricks | 10 DBU avg | $4,000 |
| Azure Machine Learning | Compute + inference | $6,000 |
| Azure OpenAI | 10M tokens/day | $3,000 |
| API Management | Premium tier, 8 regions | $14,400 |
| Azure Monitor | 500 GB/day ingestion | $5,500 |
| Networking | Front Door, Private Link | $3,000 |
| **Total** | | **~$96,200/month** |
| **Per MAU** | 1M MAU | **$0.096/MAU** |

*Note: Costs scale sub-linearly with increased MAU due to reserved capacity and bulk discounts.*

## Next Steps

1. Review and approve architecture
2. Set up Azure subscriptions and resource groups
3. Deploy baseline infrastructure (see `infrastructure/bicep/main.bicep`)
4. Configure CI/CD pipelines
5. Implement monitoring and alerting
6. Onboard first game title

## References

- [Azure Event Hubs Best Practices](https://learn.microsoft.com/en-us/azure/event-hubs/event-hubs-best-practices)
- [Azure Data Explorer for Gaming](https://learn.microsoft.com/en-us/azure/data-explorer/)
- [Azure Machine Learning MLOps](https://learn.microsoft.com/en-us/azure/machine-learning/concept-model-management-and-deployment)
- [Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/)
