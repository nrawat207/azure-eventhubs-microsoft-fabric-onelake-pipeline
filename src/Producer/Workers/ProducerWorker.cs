using System.Diagnostics;
using Azure.Messaging.EventHubs;
using Azure.Messaging.EventHubs.Producer;
using Microsoft.Extensions.Options;
using Producer.Configuration;
using Producer.Domain;
using Producer.Health;
using Producer.Messaging;
using Producer.Telemetry;

namespace Producer.Workers;

/// <summary>
/// Generates synthetic transactions and enqueues them to Event Hubs at a target rate.
/// Failed batches are counted, not resent. Latency is measured for enqueue only;
/// end-to-end latency is measured downstream.
/// </summary>
public sealed class ProducerWorker(
    IOptions<ProducerOptions> options,
    EventHubClientFactory clientFactory,
    ProducerTelemetry telemetry,
    ProducerHealth health,
    IHostApplicationLifetime lifetime,
    ILogger<ProducerWorker> logger) : BackgroundService
{
    private static readonly TimeSpan FlushTimeout = TimeSpan.FromSeconds(30);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        var settings = options.Value;
        var runId = Guid.NewGuid().ToString("N");
        var generator = new TransactionGenerator(settings.Seed, settings.InvalidEventPercentage / 100.0);
        var bucket = new TokenBucket(settings.TargetEventsPerSecond, settings.BurstSeconds * settings.TargetEventsPerSecond);
        var deadline = settings.DurationSeconds > 0
            ? TimeProvider.System.GetUtcNow().AddSeconds(settings.DurationSeconds)
            : (DateTimeOffset?)null;

        logger.LogInformation(
            "Run {RunId} starting: target {TargetEventsPerSecond} events/s, duration {DurationSeconds}s (0 = until stopped), invalid {InvalidEventPercentage}%.",
            runId, settings.TargetEventsPerSecond, settings.DurationSeconds, settings.InvalidEventPercentage);

        var stopwatch = Stopwatch.StartNew();
        await using var client = clientFactory.Create();
        try
        {
            while (!stoppingToken.IsCancellationRequested
                && (deadline is null || TimeProvider.System.GetUtcNow() < deadline))
            {
                health.Heartbeat();
                await bucket.WaitAsync(stoppingToken);

                var generated = generator.Next(DateTimeOffset.UtcNow);
                var started = Stopwatch.GetTimestamp();
                await client.EnqueueEventAsync(
                    new EventData(generated.Body),
                    new EnqueueEventOptions { PartitionKey = generated.PartitionKey },
                    stoppingToken);

                telemetry.RecordEnqueued(generated.IsIntentionallyInvalid, Stopwatch.GetElapsedTime(started));
            }
        }
        catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
        {
            logger.LogInformation("Run {RunId} cancelled, flushing buffered events.", runId);
        }
        finally
        {
            using var flushCts = new CancellationTokenSource(FlushTimeout);
            try
            {
                await client.FlushAsync(flushCts.Token);
            }
            catch (OperationCanceledException)
            {
                logger.LogWarning("Run {RunId} flush timed out after {TimeoutSeconds}s; remaining buffered events were not confirmed.", runId, FlushTimeout.TotalSeconds);
            }

            LogSummary(runId, stopwatch.Elapsed);
        }

        if (settings.DurationSeconds > 0)
        {
            lifetime.StopApplication();
        }
    }

    private void LogSummary(string runId, TimeSpan elapsed)
    {
        var counters = telemetry.Snapshot();
        logger.LogInformation(
            "Run {RunId} summary: elapsed {ElapsedSeconds:F1}s, enqueued {Enqueued}, invalidGenerated {InvalidGenerated}, eventsSent {EventsSent}, eventsFailed {EventsFailed}, batchesSucceeded {BatchesSucceeded}, batchesFailed {BatchesFailed}.",
            runId, elapsed.TotalSeconds, counters.Enqueued, counters.InvalidGenerated, counters.EventsSent,
            counters.EventsFailed, counters.BatchesSucceeded, counters.BatchesFailed);
    }
}
