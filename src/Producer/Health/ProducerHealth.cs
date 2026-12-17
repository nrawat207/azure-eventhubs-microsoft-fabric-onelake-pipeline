using Microsoft.Extensions.Diagnostics.HealthChecks;

namespace Producer.Health;

/// <summary>Reports unhealthy until the worker records a heartbeat, and again when heartbeats stop.</summary>
public sealed class ProducerHealth : IHealthCheck
{
    private static readonly TimeSpan StaleAfter = TimeSpan.FromSeconds(60);

    private readonly TimeProvider _timeProvider;
    private readonly object _gate = new();
    private DateTimeOffset? _lastHeartbeat;

    public ProducerHealth(TimeProvider? timeProvider = null)
    {
        _timeProvider = timeProvider ?? TimeProvider.System;
    }

    public void Heartbeat()
    {
        lock (_gate)
        {
            _lastHeartbeat = _timeProvider.GetUtcNow();
        }
    }

    public Task<HealthCheckResult> CheckHealthAsync(HealthCheckContext context, CancellationToken cancellationToken = default)
    {
        DateTimeOffset? last;
        lock (_gate)
        {
            last = _lastHeartbeat;
        }

        if (last is null)
        {
            return Task.FromResult(HealthCheckResult.Unhealthy("No heartbeat recorded yet."));
        }

        var age = _timeProvider.GetUtcNow() - last.Value;
        return Task.FromResult(age > StaleAfter
            ? HealthCheckResult.Unhealthy($"Last heartbeat {age.TotalSeconds:F0}s ago.")
            : HealthCheckResult.Healthy());
    }
}
