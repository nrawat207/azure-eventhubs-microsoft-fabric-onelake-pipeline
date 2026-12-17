using System.Diagnostics.Metrics;

namespace Producer.Telemetry;

public sealed class ProducerTelemetry : IDisposable
{
    public const string MeterName = "Producer";

    private readonly Meter _meter;
    private readonly Counter<long> _eventsSent;
    private readonly Counter<long> _eventsFailed;
    private readonly Counter<long> _batchesSucceeded;
    private readonly Counter<long> _batchesFailed;
    private readonly Counter<long> _eventsInvalidGenerated;
    private readonly Histogram<double> _enqueueDuration;

    private long _enqueued;
    private long _invalidGenerated;
    private long _sent;
    private long _failed;
    private long _batchesOk;
    private long _batchesBad;

    public ProducerTelemetry()
    {
        _meter = new Meter(MeterName, "1.0.0");
        _eventsSent = _meter.CreateCounter<long>("producer.events.sent", "{event}", "Events in batches acknowledged by Event Hubs.");
        _eventsFailed = _meter.CreateCounter<long>("producer.events.failed", "{event}", "Events in batches that Event Hubs did not acknowledge. Not resent by the producer.");
        _batchesSucceeded = _meter.CreateCounter<long>("producer.batches.succeeded", "{batch}");
        _batchesFailed = _meter.CreateCounter<long>("producer.batches.failed", "{batch}");
        _eventsInvalidGenerated = _meter.CreateCounter<long>("producer.events.invalid_generated", "{event}", "Events generated on purpose to violate the contract.");
        _enqueueDuration = _meter.CreateHistogram<double>("producer.enqueue.duration", "ms", "Time to hand one event to the buffered producer.");
    }

    public void RecordEnqueued(bool isIntentionallyInvalid, TimeSpan duration)
    {
        Interlocked.Increment(ref _enqueued);
        if (isIntentionallyInvalid)
        {
            Interlocked.Increment(ref _invalidGenerated);
            _eventsInvalidGenerated.Add(1);
        }

        _enqueueDuration.Record(duration.TotalMilliseconds);
    }

    public void RecordBatchSucceeded(int eventCount)
    {
        Interlocked.Increment(ref _batchesOk);
        Interlocked.Add(ref _sent, eventCount);
        _batchesSucceeded.Add(1);
        _eventsSent.Add(eventCount);
    }

    public void RecordBatchFailed(int eventCount)
    {
        Interlocked.Increment(ref _batchesBad);
        Interlocked.Add(ref _failed, eventCount);
        _batchesFailed.Add(1);
        _eventsFailed.Add(eventCount);
    }

    public RunCounters Snapshot() => new(
        Volatile.Read(ref _enqueued),
        Volatile.Read(ref _invalidGenerated),
        Volatile.Read(ref _sent),
        Volatile.Read(ref _failed),
        Volatile.Read(ref _batchesOk),
        Volatile.Read(ref _batchesBad));

    public void Dispose() => _meter.Dispose();
}

public sealed record RunCounters(
    long Enqueued,
    long InvalidGenerated,
    long EventsSent,
    long EventsFailed,
    long BatchesSucceeded,
    long BatchesFailed);
