# Player Session Telemetry Simulator

Generate realistic gaming telemetry data for testing the Player Experience Platform.

## Features

- **Realistic Data**: Simulates actual player behavior with regional latency, device performance, and network conditions
- **Multiple Regions**: 6 global regions (US East/West, EU, APAC, South America, Middle East)
- **Device Types**: PC, PlayStation, Xbox, Mobile with appropriate FPS characteristics
- **QoE Calculation**: Automatic Quality of Experience scoring based on latency, jitter, packet loss, and FPS
- **Anomaly Injection**: Random degradation events (5% chance) for testing alerting
- **Concurrent Sessions**: Simulates multiple active player sessions
- **Event Hubs Integration**: Send directly to Azure Event Hubs endpoint
- **JSON Export**: Save generated events to file for analysis

## Installation

```bash
# Navigate to tools directory
cd tools

# Install dependencies
pip install -r requirements.txt
```

## Usage

### Basic Usage (Local Generation)

Generate events locally without sending to Azure:

```bash
# Generate 100 events from 5 sessions
python telemetry_simulator.py --sessions 5 --events 20 --output events.json
```

### Send to Azure Event Hubs

Send events to your deployed Azure infrastructure:

```bash
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_API_KEY \
  --sessions 10 \
  --events 50
```

### Continuous Simulation

Run long-running simulation for stress testing:

```bash
# 20 concurrent sessions, 1000 events each, 2 seconds between events
python telemetry_simulator.py \
  --sessions 20 \
  --events 1000 \
  --interval 2.0 \
  --endpoint https://your-apim.azure-api.net/api/telemetry
```

### Load Testing

High-volume load test:

```bash
# 50 sessions, 500 events each, 0.5 second intervals
python telemetry_simulator.py \
  --sessions 50 \
  --events 500 \
  --interval 0.5 \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_KEY
```

## Command Line Options

| Option | Description | Default |
|--------|-------------|---------|
| `--sessions` | Number of concurrent player sessions | 10 |
| `--events` | Number of events per session | 20 |
| `--interval` | Seconds between events | 1.0 |
| `--endpoint` | Event Hubs endpoint URL | None (local only) |
| `--api-key` | API key for authentication | None |
| `--output` | Output JSON file path | None |

## Generated Data Schema

Each telemetry event includes:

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

## Regional Characteristics

The simulator uses realistic regional configurations:

| Region | Base Latency | Player Distribution |
|--------|-------------|---------------------|
| US East | 25ms | 30% |
| US West | 35ms | 25% |
| EU West | 42ms | 20% |
| Asia Pacific | 58ms | 15% |
| South America | 72ms | 7% |
| Middle East | 45ms | 3% |

## Device Types

| Device | Base FPS | Distribution |
|--------|----------|--------------|
| PC | 120 FPS | 50% |
| PlayStation | 60 FPS | 25% |
| Xbox | 60 FPS | 20% |
| Mobile | 30 FPS | 5% |

## QoE Calculation

Quality of Experience (0-100) calculated using:

```
QoE = (latency_score × 0.30) + 
      (jitter_score × 0.20) + 
      (packet_loss_score × 0.30) + 
      (fps_score × 0.20)
```

Where:
- **Latency Score**: 100 - (latency / 2) → 0ms = 100, 200ms = 0
- **Jitter Score**: 100 - (jitter × 4) → 0ms = 100, 25ms = 0
- **Packet Loss Score**: 100 - (packet_loss × 10) → 0% = 100, 10% = 0
- **FPS Score**: (fps / 60) × 100 → 60fps = 100

## Example Output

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

## Integration with Platform

### 1. Local Testing (No Azure)

```bash
# Generate sample data for inspection
python telemetry_simulator.py --sessions 5 --events 10 --output sample.json

# Inspect generated data
cat sample.json | jq '.[0]'
```

### 2. Azure Functions Local Testing

```bash
# Start Azure Functions locally (from src/ingestion/event-validator)
func start

# Send events to local function
python telemetry_simulator.py \
  --endpoint http://localhost:7071/api/TelemetryValidator \
  --sessions 3 \
  --events 10
```

### 3. Azure Event Hubs Testing

```bash
# Get endpoint from deployed Azure infrastructure
ENDPOINT=$(az apim show --name <apim-name> --resource-group <rg> --query gatewayUrl -o tsv)

# Send telemetry
python telemetry_simulator.py \
  --endpoint ${ENDPOINT}/api/telemetry \
  --api-key <your-api-key> \
  --sessions 10 \
  --events 100
```

### 4. Load Testing

```bash
# High volume test - 10,000 events
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_KEY \
  --sessions 50 \
  --events 200 \
  --interval 0.1
```

## Use Cases

### Development
- Test event validation logic
- Verify QoE calculation
- Debug data pipeline

### Testing
- Integration testing with Azure Functions
- End-to-end pipeline validation
- Dashboard real-time updates

### Load Testing
- Event Hubs throughput testing
- Stream Analytics performance
- ADX ingestion capacity

### Demo
- Generate data for live demos
- Populate dashboards with realistic data
- Show real-time incident detection

## Anomaly Scenarios

The simulator automatically injects realistic anomalies:

- **Network Degradation** (5% chance): 1.5x - 3x latency increase, 2x - 5x packet loss
- **Crashes** (2% chance): Random crash events
- **Disconnects** (1% chance): Player disconnection events
- **High Latency**: Regional variance creates natural spikes
- **FPS Drops**: Correlated with high latency

## Tips

1. **Start Small**: Begin with 5 sessions, 10 events to verify connectivity
2. **Monitor Azure**: Watch Event Hubs metrics during load tests
3. **Check Dashboards**: Verify events appear in real-time dashboard
4. **Save Samples**: Use `--output` to save events for debugging
5. **Rate Limiting**: Use `--interval` to control event rate

## Troubleshooting

**Issue**: Connection errors to Event Hubs
- **Fix**: Verify endpoint URL and API key
- **Check**: Network connectivity, firewall rules

**Issue**: High failure rate
- **Fix**: Reduce `--sessions` or increase `--interval`
- **Check**: Event Hubs throttling limits

**Issue**: No events in dashboard
- **Fix**: Verify Stream Analytics job is running
- **Check**: ADX ingestion pipeline

## Advanced Usage

### Custom Event Generation

Modify `telemetry_simulator.py` to add custom fields:

```python
# Add custom event properties
event['customField'] = 'customValue'
```

### Player Behavior Simulation

Adjust player profile weights:

```python
# In TelemetrySimulator class
self.player_profiles[player_id] = {
    'skill_level': random.randint(1, 100),
    'is_whale': random.random() < 0.10,  # 10% whales
}
```

### Regional Configuration

Modify regional characteristics:

```python
REGIONS = {
    'us-east': {'base_latency': 25, 'variance': 10, 'player_weight': 0.30},
    # Add your custom region
    'custom-region': {'base_latency': 50, 'variance': 15, 'player_weight': 0.05},
}
```

## License

Part of the Azure Gaming Player Experience Platform

---

**Happy Testing! 🎮📊**
