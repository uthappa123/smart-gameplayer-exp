# Azure Data Explorer (KQL) Query Library
# Player Smart Monitoring & Experience Platform

## Table of Contents
- [QoE Monitoring](#qoe-monitoring)
- [Performance Analysis](#performance-analysis)
- [Player Behavior](#player-behavior)
- [Incident Detection](#incident-detection)
- [Churn Analysis](#churn-analysis)

---

## QoE Monitoring

### Average QoE by Region (Last 24 Hours)
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| summarize 
    AvgQoE = avg(QoEScore),
    P50QoE = percentile(QoEScore, 50),
    P95QoE = percentile(QoEScore, 95),
    P99QoE = percentile(QoEScore, 99),
    SessionCount = count()
    by Region
| order by AvgQoE asc
```

### QoE Trend by Region (Hourly)
```kusto
PlayerSessions
| where Timestamp > ago(7d)
| summarize AvgQoE = avg(QoEScore) by Region, bin(Timestamp, 1h)
| render timechart
```

### Top 10 Worst QoE Sessions
```kusto
PlayerSessions
| where Timestamp > ago(1h)
| top 10 by QoEScore asc
| project Timestamp, PlayerId, SessionId, Region, QoEScore, Latency, PacketLoss, FPS
```

### QoE Distribution Histogram
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| summarize count() by bin(QoEScore, 5), Region
| render columnchart
```

---

## Performance Analysis

### Network Performance by ISP
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| summarize 
    AvgLatency = avg(Latency),
    AvgJitter = avg(Jitter),
    AvgPacketLoss = avg(PacketLoss),
    SessionCount = count()
    by ISP, Region
| where SessionCount > 100  // Filter ISPs with sufficient data
| order by AvgLatency desc
```

### FPS Performance by Device & GPU
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| summarize 
    AvgFPS = avg(FPS),
    P50FPS = percentile(FPS, 50),
    P95FPS = percentile(FPS, 95),
    SessionCount = count()
    by DeviceType, GPUModel
| where SessionCount > 50
| order by AvgFPS asc
```

### Latency Percentiles Over Time
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| summarize 
    P50Latency = percentile(Latency, 50),
    P95Latency = percentile(Latency, 95),
    P99Latency = percentile(Latency, 99)
    by bin(Timestamp, 15m)
| render timechart
```

---

## Player Behavior

### Active Players by Region (Last Hour)
```kusto
PlayerSessions
| where Timestamp > ago(1h)
| summarize UniqueePlayers = dcount(PlayerId) by Region
| order by UniquePlayers desc
```

### Session Duration Analysis
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| extend SessionDuration = datetime_diff('minute', ProcessedTimestamp, Timestamp)
| summarize 
    AvgDuration = avg(SessionDuration),
    P50Duration = percentile(SessionDuration, 50),
    P95Duration = percentile(SessionDuration, 95)
    by Region, DeviceType
| order by AvgDuration desc
```

### Platform Distribution
```kusto
PlayerSessions
| where Timestamp > ago(7d)
| summarize PlayerCount = dcount(PlayerId) by DeviceType
| render piechart
```

---

## Incident Detection

### Detect QoE Degradation (> 20% drop from baseline)
```kusto
let baseline = 
    PlayerSessions
    | where Timestamp between(ago(7d) .. ago(1d))
    | summarize BaselineQoE = avg(QoEScore) by Region;
PlayerSessions
| where Timestamp > ago(1h)
| summarize CurrentQoE = avg(QoEScore) by Region
| join kind=inner baseline on Region
| extend QoEDelta = (BaselineQoE - CurrentQoE) / BaselineQoE * 100
| where QoEDelta > 20  // Alert if > 20% degradation
| project Region, CurrentQoE, BaselineQoE, QoEDelta
| order by QoEDelta desc
```

### High Crash Rate Detection
```kusto
PlayerSessions
| where Timestamp > ago(1h)
| summarize 
    SessionsWithCrashes = countif(CrashCount > 0),
    TotalSessions = count(),
    CrashRate = (countif(CrashCount > 0) * 100.0 / count())
    by Region, GameVersion
| where CrashRate > 5  // Alert if > 5% crash rate
| order by CrashRate desc
```

### Network Anomaly Detection
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| make-series AvgLatency=avg(Latency) on Timestamp step 5m by Region
| extend Anomalies = series_decompose_anomalies(AvgLatency, 1.5)
| mv-expand Timestamp to typeof(datetime), AvgLatency to typeof(real), Anomalies to typeof(double)
| where Anomalies > 0  // Positive spike
| project Timestamp, Region, AvgLatency, AnomalyScore = Anomalies
```

---

## Churn Analysis

### Players at Risk (No Activity in 7+ Days)
```kusto
let lastSeen = 
    PlayerSessions
    | summarize LastSeen = max(Timestamp) by PlayerId;
let activePlayers = 
    PlayerSessions
    | where Timestamp > ago(21d)
    | distinct PlayerId;
activePlayers
| join kind=inner lastSeen on PlayerId
| extend DaysSinceLastSeen = datetime_diff('day', now(), LastSeen)
| where DaysSinceLastSeen >= 7 and DaysSinceLastSeen <= 21
| summarize PlayersAtRisk = count()
```

### QoE Correlation with Churn Risk
```kusto
PlayerSessions
| where Timestamp > ago(30d)
| summarize 
    AvgQoE = avg(QoEScore),
    SessionCount = count(),
    LastSession = max(Timestamp)
    by PlayerId
| extend DaysSinceLastSession = datetime_diff('day', now(), LastSession)
| extend ChurnRisk = case(
    DaysSinceLastSession >= 14, "High",
    DaysSinceLastSession >= 7, "Medium",
    "Low"
)
| summarize 
    PlayerCount = count(),
    AvgQoE = avg(AvgQoE)
    by ChurnRisk
```

### Engagement Trend (7-Day Rolling Window)
```kusto
PlayerSessions
| where Timestamp > ago(30d)
| summarize SessionCount = count() by bin(Timestamp, 1d)
| extend RollingAvg = series_fir(SessionCount, repeat(1, 7), false, false)
| render timechart
```

---

## Advanced Analytics

### Multi-Dimensional QoE Analysis
```kusto
PlayerSessions
| where Timestamp > ago(24h)
| summarize 
    AvgQoE = avg(QoEScore),
    AvgLatency = avg(Latency),
    AvgFPS = avg(FPS),
    SessionCount = count()
    by Region, DeviceType, ISP
| where SessionCount > 20
| order by AvgQoE asc
```

### Time-Series Forecasting (QoE Prediction)
```kusto
PlayerSessions
| where Timestamp > ago(30d)
| make-series QoE=avg(QoEScore) on Timestamp step 1h by Region
| extend Forecast = series_decompose_forecast(QoE, 24)  // Forecast next 24 hours
| render timechart
```

### Cohort Retention Analysis
```kusto
let cohortStart = ago(90d);
let cohortDates = range CohortDate from cohortStart to now() step 7d;
PlayerSessions
| where Timestamp >= cohortStart
| extend CohortWeek = bin(Timestamp, 7d)
| summarize FirstSeen = min(CohortWeek) by PlayerId
| join kind=inner (
    PlayerSessions
    | where Timestamp >= cohortStart
    | extend ActivityWeek = bin(Timestamp, 7d)
    | distinct PlayerId, ActivityWeek
) on PlayerId
| extend WeeksFromCohort = datetime_diff('week', ActivityWeek, FirstSeen)
| summarize PlayersActive = dcount(PlayerId) by FirstSeen, WeeksFromCohort
| order by FirstSeen asc, WeeksFromCohort asc
```

---

## Performance Queries

### Query Performance Metrics
```kusto
.show queries
| where StartedOn > ago(1h)
| summarize 
    AvgDuration = avg(Duration),
    P95Duration = percentile(Duration, 95),
    Count = count()
    by User
| order by AvgDuration desc
```

### Table Size and Ingestion Stats
```kusto
.show table PlayerSessions details
| project TableName, TotalExtentSize, TotalRowCount, HotExtentSize
```

---

## Usage Tips

1. **Time Filters**: Always use time filters (`where Timestamp > ago(24h)`) to improve query performance
2. **Aggregations**: Use `summarize` for aggregations instead of iterating over rows
3. **Partition Keys**: Leverage partition keys (Timestamp) for optimal performance
4. **Caching**: ADX caches hot data (30 days by default) for faster queries
5. **Visualization**: Use `render` commands for instant visualizations

## Sample Dashboard Queries

Save these queries in ADX dashboards for real-time monitoring:
- **QoE Overview**: QoE by Region (Last 24h)
- **Network Health**: Latency Percentiles Over Time
- **Player Activity**: Active Players by Region
- **Incident Board**: QoE Degradation Detection + High Crash Rate

---

**Query Library Version**: 1.0  
**Last Updated**: 2024-11-11  
**Contact**: platform-analytics@yourdomain.com
