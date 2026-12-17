using System.ComponentModel.DataAnnotations;

namespace Producer.Configuration;

public sealed class ProducerOptions
{
    public const string SectionName = "Producer";

    /// <summary>Fully qualified namespace, for example contoso.servicebus.windows.net. Not a connection string.</summary>
    [Required]
    public string EventHubsNamespace { get; set; } = string.Empty;

    [Required]
    public string EventHubName { get; set; } = string.Empty;

    [Range(1, 100_000)]
    public int TargetEventsPerSecond { get; set; } = 100;

    [Range(1, 60)]
    public int BurstSeconds { get; set; } = 2;

    /// <summary>0 runs until stopped. A positive value stops the run after that many seconds.</summary>
    [Range(0, 86_400)]
    public int DurationSeconds { get; set; }

    /// <summary>Share of generated events that intentionally violate the contract. Used to exercise rejection paths.</summary>
    [Range(0, 100)]
    public double InvalidEventPercentage { get; set; }

    /// <summary>Optional random seed for repeatable runs.</summary>
    public int? Seed { get; set; }

    [Range(1, 1_000_000)]
    public int MaxBufferedEvents { get; set; } = 10_000;

    [Range(1, 32)]
    public int MaxConcurrentSendsPerPartition { get; set; } = 1;

    [Range(1, 300)]
    public int MaxWaitTimeSeconds { get; set; } = 10;

    [Range(0, 10)]
    public int MaxRetries { get; set; } = 5;
}
