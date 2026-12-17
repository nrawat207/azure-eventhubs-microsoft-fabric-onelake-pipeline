using Azure.Core;
using Azure.Messaging.EventHubs;
using Azure.Messaging.EventHubs.Producer;
using Microsoft.Extensions.Options;
using Producer.Configuration;
using Producer.Telemetry;

namespace Producer.Messaging;

public sealed class EventHubClientFactory(
    IOptions<ProducerOptions> options,
    TokenCredential credential,
    ProducerTelemetry telemetry,
    ILogger<EventHubClientFactory> logger)
{
    public EventHubBufferedProducerClient Create()
    {
        var producerOptions = options.Value;
        var clientOptions = new EventHubBufferedProducerClientOptions
        {
            MaximumWaitTime = TimeSpan.FromSeconds(producerOptions.MaxWaitTimeSeconds),
            MaximumEventBufferLengthPerPartition = producerOptions.MaxBufferedEvents,
            MaximumConcurrentSendsPerPartition = producerOptions.MaxConcurrentSendsPerPartition,
            RetryOptions = new EventHubsRetryOptions { MaximumRetries = producerOptions.MaxRetries },
        };

        var client = new EventHubBufferedProducerClient(
            producerOptions.EventHubsNamespace,
            producerOptions.EventHubName,
            credential,
            clientOptions);

        client.SendEventBatchSucceededAsync += args =>
        {
            telemetry.RecordBatchSucceeded(args.EventBatch.Count);
            return Task.CompletedTask;
        };

        client.SendEventBatchFailedAsync += args =>
        {
            telemetry.RecordBatchFailed(args.EventBatch.Count);
            logger.LogWarning(args.Exception, "Batch of {EventCount} events failed for partition {PartitionId}.", args.EventBatch.Count, args.PartitionId);
            return Task.CompletedTask;
        };

        return client;
    }
}
