using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;
using Azure.Messaging.EventHubs;
using System.Text;
using System.Text.Json;
using FluentValidation;
using FluentValidation.Results;

namespace GamingPlatform.Ingestion.EventValidator;

/// <summary>
/// Azure Function for validating and enriching player telemetry events
/// Processes events from Event Hubs, validates schema, enriches with metadata
/// </summary>
public class TelemetryValidatorFunction
{
    private readonly ILogger<TelemetryValidatorFunction> _logger;
    private readonly PlayerTelemetryValidator _validator;
    private readonly GeoIpEnricher _geoIpEnricher;

    public TelemetryValidatorFunction(
        ILogger<TelemetryValidatorFunction> logger,
        PlayerTelemetryValidator validator,
        GeoIpEnricher geoIpEnricher)
    {
        _logger = logger;
        _validator = validator;
        _geoIpEnricher = geoIpEnricher;
    }

    /// <summary>
    /// Process telemetry events from Event Hubs
    /// Validates schema, enriches with geo data, filters invalid events
    /// </summary>
    [Function(nameof(TelemetryValidatorFunction))]
    [EventHubOutput("player-telemetry-validated", Connection = "EventHubConnection")]
    public async Task<EventData[]> Run(
        [EventHubTrigger("player-telemetry", Connection = "EventHubConnection", ConsumerGroup = "validator")] 
        EventData[] events,
        FunctionContext context)
    {
        _logger.LogInformation($"Processing {events.Length} telemetry events");

        var validEvents = new List<EventData>();
        var invalidCount = 0;

        foreach (var eventData in events)
        {
            try
            {
                // Deserialize event
                var telemetryJson = Encoding.UTF8.GetString(eventData.EventBody.ToArray());
                var telemetry = JsonSerializer.Deserialize<PlayerTelemetry>(telemetryJson);

                if (telemetry == null)
                {
                    _logger.LogWarning("Failed to deserialize telemetry event");
                    invalidCount++;
                    continue;
                }

                // Validate schema
                ValidationResult validationResult = await _validator.ValidateAsync(telemetry);
                
                if (!validationResult.IsValid)
                {
                    _logger.LogWarning($"Invalid telemetry event for player {telemetry.PlayerId}: {string.Join(", ", validationResult.Errors.Select(e => e.ErrorMessage))}");
                    invalidCount++;
                    continue;
                }

                // Enrich with geo data
                if (!string.IsNullOrEmpty(telemetry.ClientIp))
                {
                    var geoData = await _geoIpEnricher.EnrichAsync(telemetry.ClientIp);
                    telemetry.Country = geoData.Country;
                    telemetry.Region = geoData.Region;
                    telemetry.City = geoData.City;
                    telemetry.ISP = geoData.ISP;
                    telemetry.Latitude = geoData.Latitude;
                    telemetry.Longitude = geoData.Longitude;
                }

                // Calculate QoE score
                telemetry.QoEScore = CalculateQoEScore(telemetry);

                // Add processing metadata
                telemetry.ProcessedTimestamp = DateTimeOffset.UtcNow;
                telemetry.ProcessingVersion = "1.0";

                // Create enriched event
                var enrichedJson = JsonSerializer.Serialize(telemetry);
                var enrichedEvent = new EventData(Encoding.UTF8.GetBytes(enrichedJson));
                
                // Copy original properties
                foreach (var prop in eventData.Properties)
                {
                    enrichedEvent.Properties.Add(prop.Key, prop.Value);
                }
                
                enrichedEvent.Properties["Validated"] = true;
                enrichedEvent.Properties["EnrichedAt"] = DateTimeOffset.UtcNow.ToString("o");

                validEvents.Add(enrichedEvent);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error processing telemetry event");
                invalidCount++;
            }
        }

        _logger.LogInformation($"Processed {validEvents.Count} valid events, {invalidCount} invalid events");

        return validEvents.ToArray();
    }

    /// <summary>
    /// Calculate Quality of Experience (QoE) score from telemetry
    /// Score ranges from 0 (worst) to 100 (best)
    /// </summary>
    private double CalculateQoEScore(PlayerTelemetry telemetry)
    {
        // Latency score (30% weight): 0ms = 100, >200ms = 0
        double latencyScore = telemetry.Latency < 50 
            ? 100 
            : Math.Max(0, 100 - ((telemetry.Latency - 50) / 1.5));

        // Jitter score (20% weight): 0ms = 100, >50ms = 0
        double jitterScore = Math.Max(0, 100 - (telemetry.Jitter * 2));

        // Packet loss score (30% weight): 0% = 100, >10% = 0
        double packetLossScore = Math.Max(0, 100 - (telemetry.PacketLoss * 10));

        // FPS score (20% weight): 60+ = 100, <30 = 0
        double fpsScore = telemetry.FPS >= 60 
            ? 100 
            : Math.Max(0, (telemetry.FPS / 60.0) * 100);

        // Weighted average
        return (latencyScore * 0.3) + (jitterScore * 0.2) + (packetLossScore * 0.3) + (fpsScore * 0.2);
    }
}

/// <summary>
/// Player telemetry event model
/// </summary>
public class PlayerTelemetry
{
    public string PlayerId { get; set; } = string.Empty;
    public string SessionId { get; set; } = string.Empty;
    public DateTimeOffset Timestamp { get; set; }
    public string GameVersion { get; set; } = string.Empty;
    
    // Client info
    public string ClientIp { get; set; } = string.Empty;
    public string DeviceType { get; set; } = string.Empty;
    public string OSVersion { get; set; } = string.Empty;
    public string GPUModel { get; set; } = string.Empty;
    
    // Network metrics
    public double Latency { get; set; }  // milliseconds
    public double Jitter { get; set; }   // milliseconds
    public double PacketLoss { get; set; } // percentage
    
    // Performance metrics
    public double FPS { get; set; }
    public double CPUUsage { get; set; }
    public double GPUUsage { get; set; }
    public long MemoryUsage { get; set; } // MB
    
    // Session info
    public int CrashCount { get; set; }
    public int DisconnectCount { get; set; }
    public int MatchesPlayed { get; set; }
    
    // Enriched fields (populated by validator)
    public string? Country { get; set; }
    public string? Region { get; set; }
    public string? City { get; set; }
    public string? ISP { get; set; }
    public double? Latitude { get; set; }
    public double? Longitude { get; set; }
    public double QoEScore { get; set; }
    public DateTimeOffset? ProcessedTimestamp { get; set; }
    public string? ProcessingVersion { get; set; }
}

/// <summary>
/// FluentValidation validator for player telemetry
/// </summary>
public class PlayerTelemetryValidator : AbstractValidator<PlayerTelemetry>
{
    public PlayerTelemetryValidator()
    {
        RuleFor(x => x.PlayerId)
            .NotEmpty()
            .WithMessage("PlayerId is required")
            .MaximumLength(50);

        RuleFor(x => x.SessionId)
            .NotEmpty()
            .WithMessage("SessionId is required")
            .MaximumLength(100);

        RuleFor(x => x.Timestamp)
            .NotEmpty()
            .LessThanOrEqualTo(DateTimeOffset.UtcNow.AddMinutes(5))
            .WithMessage("Timestamp cannot be in the future");

        RuleFor(x => x.GameVersion)
            .NotEmpty()
            .Matches(@"^\d+\.\d+\.\d+$")
            .WithMessage("GameVersion must be in format X.Y.Z");

        RuleFor(x => x.Latency)
            .GreaterThanOrEqualTo(0)
            .LessThanOrEqualTo(5000)
            .WithMessage("Latency must be between 0 and 5000ms");

        RuleFor(x => x.Jitter)
            .GreaterThanOrEqualTo(0)
            .LessThanOrEqualTo(1000)
            .WithMessage("Jitter must be between 0 and 1000ms");

        RuleFor(x => x.PacketLoss)
            .GreaterThanOrEqualTo(0)
            .LessThanOrEqualTo(100)
            .WithMessage("PacketLoss must be between 0 and 100%");

        RuleFor(x => x.FPS)
            .GreaterThanOrEqualTo(0)
            .LessThanOrEqualTo(500)
            .WithMessage("FPS must be between 0 and 500");
    }
}

/// <summary>
/// GeoIP enrichment service (placeholder - integrate with MaxMind or similar)
/// </summary>
public class GeoIpEnricher
{
    private readonly ILogger<GeoIpEnricher> _logger;

    public GeoIpEnricher(ILogger<GeoIpEnricher> logger)
    {
        _logger = logger;
    }

    public async Task<GeoData> EnrichAsync(string ipAddress)
    {
        // TODO: Integrate with GeoIP service (MaxMind, IP2Location, etc.)
        // For now, return mock data
        await Task.Delay(1); // Placeholder for async operation
        
        return new GeoData
        {
            Country = "US",
            Region = "East",
            City = "NewYork",
            ISP = "Comcast",
            Latitude = 40.7128,
            Longitude = -74.0060
        };
    }
}

public class GeoData
{
    public string Country { get; set; } = string.Empty;
    public string Region { get; set; } = string.Empty;
    public string City { get; set; } = string.Empty;
    public string ISP { get; set; } = string.Empty;
    public double Latitude { get; set; }
    public double Longitude { get; set; }
}
