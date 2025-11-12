# ✅ Telemetry Simulator - Complete!

## 🎉 What Was Created

A **comprehensive, production-ready telemetry simulator** for testing your Gaming Player Experience Platform with realistic player session data.

---

## 📦 Files Created

### Core Simulator
**`tools/telemetry_simulator.py`** (500+ lines)
- Full-featured Python script for generating realistic gaming telemetry
- 6 global regions with authentic latency profiles
- 4 device types with appropriate FPS characteristics
- Automatic QoE score calculation
- Anomaly injection for testing alerts
- Event Hubs integration
- JSON export capabilities

### Documentation
1. **`tools/README.md`** - Complete documentation with:
   - Installation instructions
   - Usage examples
   - Command-line options
   - Data schema reference
   - Integration guides
   - Troubleshooting

2. **`tools/QUICKSTART.md`** - Quick reference:
   - Common commands
   - Testing scenarios
   - Expected output
   - Tips and tricks

### Setup Scripts
3. **`tools/setup.sh`** - Linux/Mac setup script
4. **`tools/setup.ps1`** - Windows PowerShell setup script
5. **`tools/requirements.txt`** - Python dependencies

### Sample Data
6. **`tools/sample_event.json`** - Example telemetry event

---

## 🚀 Quick Start

### Installation
```bash
cd tools
pip install -r requirements.txt
```

### Generate Sample Data (No Azure Required)
```bash
# Create 100 events locally
python telemetry_simulator.py --sessions 5 --events 20 --output events.json
```

### Send to Azure Event Hubs
```bash
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_API_KEY \
  --sessions 10 \
  --events 50
```

### Load Testing
```bash
# High-volume test: 10,000 events
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_KEY \
  --sessions 50 \
  --events 200 \
  --interval 0.1
```

---

## 🎯 Key Features

### Realistic Data Generation

**6 Global Regions**:
- US East (30%) - 25ms base latency
- US West (25%) - 35ms base latency
- EU West (20%) - 42ms base latency
- Asia Pacific (15%) - 58ms base latency
- South America (7%) - 72ms base latency
- Middle East (3%) - 45ms base latency

**4 Device Types**:
- PC (50%) - 120 FPS target
- PlayStation (25%) - 60 FPS
- Xbox (20%) - 60 FPS
- Mobile (5%) - 30 FPS

**Automatic QoE Calculation**:
```
QoE = (latency_score × 0.30) + 
      (jitter_score × 0.20) + 
      (packet_loss_score × 0.30) + 
      (fps_score × 0.20)
```

### Anomaly Injection

- **Network Degradation** (5% chance): 1.5x-3x latency spike
- **Crashes** (2% chance): Random crash events
- **Disconnects** (1% chance): Player disconnection
- **Correlated Issues**: FPS drops with high latency

### Integration Capabilities

✅ **Local Testing**: Generate JSON files for inspection  
✅ **Azure Functions**: Test validation logic locally  
✅ **Event Hubs**: Send directly to Azure endpoint  
✅ **Load Testing**: High-volume stress tests  
✅ **Dashboard**: Populate real-time dashboard  

---

## 📊 Generated Event Schema

```json
{
  "eventId": "uuid",
  "eventType": "PlayerTelemetry",
  "timestamp": "2025-11-11T10:30:00Z",
  "sessionId": "uuid",
  "playerId": "player_abc123",
  "region": "us-east",
  "deviceType": "PC",
  "gameMode": "Battle Royale",
  "gameVersion": "2.5.1",
  
  "latency": 28.5,
  "jitter": 3.2,
  "packetLoss": 0.45,
  
  "fps": 118.5,
  "cpuUsage": 65.2,
  "gpuUsage": 82.1,
  "memoryUsage": 68.5,
  
  "gpuModel": "NVIDIA RTX 4090",
  "driverVersion": "535.42",
  "isp": "Comcast",
  
  "timeInSession": 120,
  "kills": 12,
  "deaths": 5,
  "assists": 8,
  "score": 2450,
  
  "crashCount": 0,
  "errorCount": 1,
  "disconnectCount": 0,
  
  "qoeScore": 82.4
}
```

---

## 🧪 Testing Scenarios

### 1. Basic Validation
**Goal**: Verify pipeline works end-to-end
```bash
python telemetry_simulator.py --sessions 1 --events 5 --output test.json
```

### 2. Regional Distribution
**Goal**: Validate regional routing
```bash
python telemetry_simulator.py --sessions 10 --events 10 --output regional.json
```

### 3. Anomaly Detection
**Goal**: Trigger QoE alerts
```bash
python telemetry_simulator.py --sessions 30 --events 50
# Monitor Azure Monitor alerts for degradation
```

### 4. Dashboard Population
**Goal**: Fill dashboard with live data
```bash
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --sessions 15 --events 200 --interval 1.0
# Open dashboard while running to see real-time updates
```

### 5. Load Test
**Goal**: Test Event Hubs capacity
```bash
# 10,000 events at high speed
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --sessions 100 --events 100 --interval 0.05
```

---

## 📈 Sample Output

```
🎮 Starting Telemetry Simulator
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📊 Sessions: 10
📈 Events per session: 20
⏱️  Event interval: 1.0s
🌐 Endpoint: https://your-apim.azure-api.net/api/telemetry
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

[100.0%] Sent 10 events | Avg QoE:  78.3 | Active sessions: 10

✅ Saved 200 events to events.json

📊 Simulation Summary
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Total events generated: 200
Events sent: 200
Events failed: 0
Success rate: 100.0%
Average QoE: 78.24

Regional distribution:
  us-east            62 ( 31.0%)
  us-west            48 ( 24.0%)
  eu-west            40 ( 20.0%)
  asia-pacific       32 ( 16.0%)
  south-america      12 (  6.0%)
  middle-east         6 (  3.0%)
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

---

## 🔧 Command-Line Options

| Option | Description | Default | Example |
|--------|-------------|---------|---------|
| `--sessions` | Concurrent player sessions | 10 | `--sessions 20` |
| `--events` | Events per session | 20 | `--events 100` |
| `--interval` | Seconds between events | 1.0 | `--interval 0.5` |
| `--endpoint` | Azure endpoint URL | None | `--endpoint https://...` |
| `--api-key` | API key for auth | None | `--api-key abc123` |
| `--output` | Save to JSON file | None | `--output events.json` |

---

## 💡 Use Cases

### Development
- ✅ Test event validation logic
- ✅ Verify QoE calculation
- ✅ Debug data pipeline
- ✅ Validate schema changes

### Testing
- ✅ Integration testing with Azure Functions
- ✅ End-to-end pipeline validation
- ✅ Dashboard real-time updates
- ✅ Alert rule verification

### Load Testing
- ✅ Event Hubs throughput testing
- ✅ Stream Analytics performance
- ✅ ADX ingestion capacity
- ✅ API Management throttling

### Demo & Training
- ✅ Generate data for live demos
- ✅ Populate dashboards with realistic data
- ✅ Show real-time incident detection
- ✅ Train operators on platform

---

## 🔗 Integration Points

### 1. Azure Functions (Local)
```bash
# Terminal 1: Start Functions
cd ../src/ingestion/event-validator
func start

# Terminal 2: Send events
cd ../../../tools
python telemetry_simulator.py \
  --endpoint http://localhost:7071/api/TelemetryValidator \
  --sessions 3 --events 10
```

### 2. Event Hubs (Azure)
```bash
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_KEY \
  --sessions 10 --events 50
```

### 3. Dashboard (Real-Time)
```bash
# Start simulator
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --sessions 15 --events 200 --interval 1.0

# Open dashboard in browser
# http://localhost:3000 (if running locally)
# or https://your-static-web-app.azurestaticapps.net
```

---

## 📚 Documentation

- **Full Guide**: [tools/README.md](README.md)
- **Quick Reference**: [tools/QUICKSTART.md](QUICKSTART.md)
- **Sample Event**: [tools/sample_event.json](sample_event.json)
- **Main Platform**: [../README.md](../README.md)

---

## ✅ Complete Platform Summary

Your **Gaming Player Experience Platform** now includes:

1. ✅ **Backend Infrastructure** - 8 Bicep modules
2. ✅ **Application Code** - .NET Functions, Python ML
3. ✅ **Frontend Dashboard** - Next.js responsive UI
4. ✅ **Analytics Queries** - 20+ KQL queries
5. ✅ **Telemetry Simulator** - Realistic data generator ⭐ **NEW!**
6. ✅ **Complete Documentation** - 10+ guides

---

## 🎯 Next Steps

1. **Install Simulator**:
   ```bash
   cd tools
   pip install -r requirements.txt
   ```

2. **Generate Sample Data**:
   ```bash
   python telemetry_simulator.py --sessions 5 --events 10 --output test.json
   ```

3. **Inspect Events**:
   ```bash
   cat test.json | jq '.[0]'
   ```

4. **Deploy Azure Infrastructure** (if not done):
   ```bash
   cd ../infrastructure/bicep
   az deployment sub create --location centralus \
     --template-file main.bicep \
     --parameters parameters/prod.parameters.json
   ```

5. **Send Events to Azure**:
   ```bash
   cd ../../tools
   python telemetry_simulator.py \
     --endpoint https://your-apim.azure-api.net/api/telemetry \
     --api-key YOUR_KEY \
     --sessions 10 --events 50
   ```

6. **Monitor Dashboard**:
   - Open frontend dashboard
   - Watch real-time QoE metrics update
   - Verify regional distribution
   - Check for anomaly alerts

---

**🎮 Your telemetry simulator is ready for testing! Generate realistic player data and validate your entire platform end-to-end!**

**Total Project Files**: 41+  
**Telemetry Simulator**: 500+ lines of Python  
**Status**: ✅ **PRODUCTION READY**
