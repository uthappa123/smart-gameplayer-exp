# Azure Gaming Player Experience Platform

## 🎯 Vision
A comprehensive Player Smart Monitoring & Experience Platform that provides real-time visibility into player Quality of Experience (QoE), game health, and live operations—powered end-to-end by Azure services.

## 🏗️ Architecture Overview

This platform implements a complete telemetry ingestion, analytics, ML, and action system for online gaming experiences.

### Core Components

#### 1. **Ingestion Layer**
- **Azure Front Door** - Global WAF + anycast routing
- **Azure API Management** - Regional gateways with circuit breakers
- **Azure Event Hubs** - High-throughput Kafka-compatible event streaming (millions of events/sec)
- **Azure Functions** - Event validation & enrichment
- **Azure Web PubSub** - Real-time WebSocket pub/sub for dashboards

#### 2. **Stream Processing & Analytics**
- **Azure Stream Analytics** - Real-time QoE scoring and aggregation
- **Azure Data Explorer (ADX)** - Time-series analytics with KQL (sub-second queries)
- **ADLS Gen2** - Medallion architecture (bronze/silver/gold layers)
- **Azure Databricks** - ELT and ML feature engineering

#### 3. **Storage & Data Lake**
- **ADLS Gen2** - Immutable raw data (Event Hubs Capture → Parquet)
- **Azure Data Explorer** - Hot path analytics (7-90 day retention)
- **Azure Synapse** - Cold path analytics and warehousing

#### 4. **Machine Learning & AI**
- **Azure Machine Learning** - MLOps for churn, anomaly detection, skill models
- **Azure OpenAI** - Incident summaries, RCA drafts, support assist
- **Azure AI Content Safety** - Chat/voice/text toxicity detection
- **Online Inference** - AKS or Azure Functions for real-time scoring

#### 5. **Observability**
- **Azure Monitor / Application Insights** - OpenTelemetry traces
- **Container Insights** - AKS/VMSS monitoring
- **Network Watcher** - Connection monitoring
- **Power BI** - Executive dashboards and deep analytics

#### 6. **Automation & Orchestration**
- **Azure Event Grid** - State change events and routing
- **Azure Logic Apps** - Workflow automation (tickets, notifications)
- **Azure Monitor Alerts** - QoE threshold violations
- **Autoscale** - AKS HPA, VMSS based on QoE signals

#### 7. **Security & Governance**
- **Microsoft Entra ID B2C** - Player authentication
- **Microsoft Entra ID** - Internal user authentication
- **Azure Key Vault** - Secrets management
- **Azure Private Link** - Network isolation
- **Microsoft Purview** - Data catalog and lineage

## 📊 Key Features

### 1. Player Experience & QoE
- Real-time QoE scoring (0-100) combining:
  - Latency, jitter, packet loss
  - FPS, crashes, retries
  - Region and device normalization
- ISP/Region performance heatmaps
- Incident detection (e.g., "Elevated packet loss for JP East")
- Device & driver intelligence
- Guided troubleshooting workflows

### 2. Game Health & Stability
- Crash analytics with stack traces
- Frame pacing & CPU/GPU bottleneck analysis
- Network path diagnostics
- Build-over-build regression tracking

### 3. LiveOps / SRE Dashboard
- Real-time incident board (p50/p95/p99 QoE)
- Autoscale recommendations
- Change impact analysis (rollout vs QoE)
- Integrated runbooks

### 4. Data Science & ML
- Churn prediction & LTV models
- Seasonality-aware anomaly detection
- Matchmaking skill balance optimization
- Toxicity trend reporting

### 5. Player Support
- Single-click session lookups
- Auto-enriched support tickets
- LLM-powered incident summaries and RCA

## 🎭 Personas & Use Cases

| Persona | Key Use Cases |
|---------|---------------|
| **LiveOps/SRE** | Detect regional QoE drops, crashes, server exhaustion, network issues |
| **Gameplay Engineers** | Crash signatures, frame pacing regressions, perf-by-build analysis |
| **Data Scientists** | Churn/LTV prediction, anomaly detection, matchmaking tuning |
| **Player Support** | Per-session diagnostics, guided troubleshooting, enriched tickets |
| **Leadership** | Executive scorecards, trend analysis, release impact, cost efficiency |

## 📁 Project Structure

```
AzGamingPlayerExp/
├── docs/                           # Architecture & design documentation
│   ├── architecture.md             # Detailed architecture diagrams
│   ├── deployment-guide.md         # Step-by-step deployment
│   ├── operations-runbook.md       # SRE runbooks
│   └── api-specification.md        # API contracts
├── infrastructure/                 # Infrastructure as Code
│   ├── bicep/                      # Bicep templates
│   │   ├── main.bicep              # Main orchestration
│   │   ├── modules/                # Modular components
│   │   │   ├── ingestion.bicep     # Event Hubs, APIM, Functions
│   │   │   ├── analytics.bicep     # ADX, Synapse, ADLS
│   │   │   ├── ml.bicep            # Azure ML, OpenAI
│   │   │   ├── monitoring.bicep    # Monitor, Alerts, Dashboards
│   │   │   └── security.bicep      # Key Vault, Entra ID, Private Link
│   │   └── parameters/             # Environment-specific params
│   └── terraform/                  # (Alternative) Terraform modules
├── src/                            # Application source code
│   ├── ingestion/                  # Event ingestion services
│   │   ├── event-validator/        # Azure Function for validation
│   │   ├── event-enricher/         # Azure Function for enrichment
│   │   └── client-sdks/            # Unity, Unreal, JS SDKs
│   ├── analytics/                  # Analytics & processing
│   │   ├── qoe-scoring/            # Stream Analytics queries
│   │   ├── adx-queries/            # KQL query library
│   │   └── batch-processing/       # Databricks notebooks
│   ├── ml/                         # Machine Learning pipelines
│   │   ├── churn-prediction/       # Azure ML pipeline
│   │   ├── anomaly-detection/      # Azure ML pipeline
│   │   ├── toxicity-detection/     # Content Safety integration
│   │   └── model-serving/          # AKS/Functions inference
│   ├── api/                        # REST APIs
│   │   ├── player-api/             # Player-facing APIs
│   │   ├── liveops-api/            # LiveOps/SRE APIs
│   │   └── support-api/            # Support ticket APIs
│   ├── webapp/                     # Real-time dashboards
│   │   ├── liveops-dashboard/      # Next.js + Web PubSub
│   │   └── player-support/         # Support portal
│   └── automation/                 # Automation & orchestration
│       ├── logic-apps/             # Workflow definitions
│       └── runbooks/               # Azure Automation runbooks
├── tests/                          # Integration & load tests
│   ├── integration/                # API integration tests
│   └── load/                       # Azure Load Testing configs
└── .azuredevops/                   # CI/CD pipelines
    └── pipelines/                  # YAML pipeline definitions
```

## 🚀 Quick Start

### Prerequisites
- Azure subscription with appropriate permissions
- Azure CLI (`az`) installed
- Bicep CLI installed
- .NET 8.0 SDK (for Azure Functions)
- Node.js 18+ (for client SDKs and web apps)
- Python 3.11+ (for ML pipelines)

### Deployment Steps

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd AzGamingPlayerExp
   ```

2. **Configure environment**
   ```bash
   # Copy and edit parameters
   cp infrastructure/bicep/parameters/dev.parameters.json.example \
      infrastructure/bicep/parameters/dev.parameters.json
   ```

3. **Deploy infrastructure**
   ```bash
   cd infrastructure/bicep
   az deployment sub create \
     --location eastus \
     --template-file main.bicep \
     --parameters @parameters/dev.parameters.json
   ```

4. **Deploy application services**
   ```bash
   # See docs/deployment-guide.md for detailed steps
   ```

5. **Configure monitoring and alerts**
   ```bash
   # See docs/operations-runbook.md
   ```

## 📈 Data Flow

```
Player Clients (Unity/Unreal/Web)
    ↓ HTTPS/gRPC
Azure Front Door (Global WAF)
    ↓
API Management (Regional)
    ↓
Azure Functions (Validate/Enrich)
    ↓
Event Hubs (Kafka) ─→ Event Hubs Capture → ADLS Gen2 (Raw/Bronze)
    ↓                                              ↓
Stream Analytics                            Databricks (ELT)
    ↓                                              ↓
Azure Data Explorer ←──────────────────── ADLS Gen2 (Silver/Gold)
    ↓
┌───┴────────────────────┬───────────────────────┐
│                        │                       │
Real-time Dashboard    Azure ML (Inference)   Power BI
(Web PubSub)           (Churn/Anomaly)        (Analytics)
```

## 🔐 Security Considerations

- **Authentication**: Managed Identity for all service-to-service communication
- **Network**: Private Link for all data plane operations
- **Secrets**: Azure Key Vault with automatic rotation
- **Data**: Encryption at rest (all storage) and in transit (TLS 1.2+)
- **Access**: RBAC with least privilege principle
- **Compliance**: Microsoft Purview for data governance

## 📊 Monitoring & Observability

- **Application Insights** - Distributed tracing (OpenTelemetry)
- **Azure Monitor** - Metrics and logs aggregation
- **Custom Metrics** - QoE scores, churn risk, toxicity trends
- **Dashboards** - Grafana + Power BI for multi-persona views
- **Alerts** - Proactive notifications on threshold violations

## 🔄 CI/CD

- **Infrastructure**: Bicep deployments via Azure DevOps/GitHub Actions
- **Applications**: Multi-stage pipelines (dev → staging → prod)
- **ML Models**: MLOps with Azure ML pipelines
- **Quality Gates**: Automated testing, security scanning, cost validation

## 🧪 Testing Tools

### Telemetry Simulator
Generate realistic player session data for testing the platform:

```bash
# Navigate to tools directory
cd tools

# Install dependencies
pip install -r requirements.txt

# Generate sample data locally
python telemetry_simulator.py --sessions 5 --events 20 --output events.json

# Send to Azure Event Hubs
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_KEY \
  --sessions 10 --events 50
```

**Features**:
- 6 global regions with realistic latency profiles
- 4 device types (PC, PlayStation, Xbox, Mobile)
- Automatic QoE score calculation
- Anomaly injection (network degradation, crashes)
- Load testing capabilities

📖 **Full Documentation**: [tools/README.md](tools/README.md) | [Quick Start](tools/QUICKSTART.md)

## 📚 Documentation

- [Architecture Deep Dive](docs/architecture.md)
- [Deployment Guide](docs/deployment-guide.md)
- [Operations Runbook](docs/operations-runbook.md)
- [API Specification](docs/api-specification.md)
- [KQL Query Library](src/analytics/adx-queries/README.md)
- [Telemetry Simulator](tools/README.md)
- [Frontend Dashboard](src/webapp/README.md)

## 🤝 Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on contributing to this project.

## 📄 License

See [LICENSE](LICENSE) for license information.

## 🆘 Support

For support, please open an issue in the GitHub repository or contact the platform team.

---

**Built with Azure ❤️ for Gaming Excellence**
