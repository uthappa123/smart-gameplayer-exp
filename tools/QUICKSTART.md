# 🎮 Telemetry Simulator - Quick Reference

## Installation

```bash
cd tools
pip install -r requirements.txt
```

## Common Commands

### 1. Generate Sample Data (No Azure Required)
```bash
# Create 100 events from 5 players
python telemetry_simulator.py --sessions 5 --events 20 --output sample.json

# View generated event
cat sample.json | head -n 50
```

### 2. Test Locally with Azure Functions
```bash
# Terminal 1: Start Azure Functions
cd ../src/ingestion/event-validator
func start

# Terminal 2: Send test events
cd ../../../tools
python telemetry_simulator.py \
  --endpoint http://localhost:7071/api/TelemetryValidator \
  --sessions 3 \
  --events 10
```

### 3. Send to Azure Event Hubs (Production)
```bash
# Get your APIM endpoint from Azure
APIM_ENDPOINT="https://your-apim.azure-api.net"

# Send telemetry
python telemetry_simulator.py \
  --endpoint ${APIM_ENDPOINT}/api/telemetry \
  --api-key YOUR_API_KEY \
  --sessions 10 \
  --events 50
```

### 4. Load Testing
```bash
# Stress test: 50 concurrent sessions, 10,000 total events
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --api-key YOUR_KEY \
  --sessions 50 \
  --events 200 \
  --interval 0.1
```

### 5. Continuous Simulation (Demo Mode)
```bash
# Long-running simulation for live demos
python telemetry_simulator.py \
  --sessions 20 \
  --events 1000 \
  --interval 2.0 \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --output demo_events.json
```

## Parameters

| Parameter | Description | Default | Example |
|-----------|-------------|---------|---------|
| `--sessions` | Concurrent player sessions | 10 | `--sessions 20` |
| `--events` | Events per session | 20 | `--events 100` |
| `--interval` | Seconds between events | 1.0 | `--interval 0.5` |
| `--endpoint` | Azure endpoint URL | None | `--endpoint https://...` |
| `--api-key` | API key | None | `--api-key abc123` |
| `--output` | Save to JSON file | None | `--output events.json` |

## Expected Output

```
🎮 Starting Telemetry Simulator
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📊 Sessions: 10
📈 Events per session: 20
⏱️  Event interval: 1.0s
🌐 Endpoint: https://your-apim.azure-api.net/api/telemetry
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

[100.0%] Sent 10 events | Avg QoE:  78.3 | Active sessions: 10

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
```

## Regions Simulated

- **US East** (30%): 25ms base latency
- **US West** (25%): 35ms base latency
- **EU West** (20%): 42ms base latency
- **Asia Pacific** (15%): 58ms base latency
- **South America** (7%): 72ms base latency
- **Middle East** (3%): 45ms base latency

## Device Mix

- **PC** (50%): 120 FPS target
- **PlayStation** (25%): 60 FPS
- **Xbox** (20%): 60 FPS
- **Mobile** (5%): 30 FPS

## Testing Scenarios

### Scenario 1: Basic Functionality Test
**Goal**: Verify pipeline works end-to-end
```bash
python telemetry_simulator.py --sessions 1 --events 5 --output test.json
```

### Scenario 2: Regional Distribution Test
**Goal**: Validate regional routing
```bash
python telemetry_simulator.py --sessions 10 --events 10 --output regional.json
# Check regional.json for distribution
```

### Scenario 3: QoE Anomaly Detection
**Goal**: Trigger QoE alerts
```bash
# High volume to increase anomaly chance
python telemetry_simulator.py --sessions 30 --events 50
# Monitor Azure Monitor alerts
```

### Scenario 4: Dashboard Population
**Goal**: Fill dashboard with live data
```bash
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --sessions 15 \
  --events 200 \
  --interval 1.0
# Open dashboard while running
```

### Scenario 5: Throughput Test
**Goal**: Test Event Hubs capacity
```bash
# 10,000 events at high speed
python telemetry_simulator.py \
  --endpoint https://your-apim.azure-api.net/api/telemetry \
  --sessions 100 \
  --events 100 \
  --interval 0.05
```

## Troubleshooting

**Problem**: `requests` module not found
```bash
pip install requests
```

**Problem**: Connection timeout to Azure
- Check firewall/VPN
- Verify endpoint URL is correct
- Test with `curl` first

**Problem**: High failure rate
- Reduce `--sessions` 
- Increase `--interval`
- Check Event Hubs throttling limits

**Problem**: No data in dashboard
- Verify Stream Analytics job is running
- Check Event Hubs data ingestion
- Query ADX directly with KQL

## Integration Points

### 1. Azure Functions (Validation)
Events → APIM → Functions → Event Hubs

### 2. Event Hubs (Ingestion)
Events → Event Hubs → Stream Analytics / ADX

### 3. Dashboard (Visualization)
Events → Web PubSub → Frontend

### 4. ADX (Storage & Query)
Events → ADX → KQL Queries → Dashboard

## Tips

✅ **Start small** - Test with 5 sessions first  
✅ **Monitor Azure** - Watch Event Hubs metrics  
✅ **Save samples** - Use `--output` for debugging  
✅ **Check logs** - Review Application Insights  
✅ **Rate limit** - Use `--interval` to control flow  

## Next Steps

1. Generate sample data locally
2. Test with local Azure Functions
3. Deploy to Azure
4. Send test events to cloud
5. Monitor dashboard for real-time updates
6. Run load tests
7. Validate alerting rules

---

**For full documentation**: See `tools/README.md`
