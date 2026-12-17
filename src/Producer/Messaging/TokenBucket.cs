namespace Producer.Messaging;

/// <summary>Token bucket rate limiter. Waits instead of dropping events.</summary>
public sealed class TokenBucket
{
    private readonly double _ratePerSecond;
    private readonly double _capacity;
    private readonly TimeProvider _timeProvider;
    private readonly object _gate = new();
    private double _tokens;
    private long _lastTimestamp;

    public TokenBucket(double ratePerSecond, double capacity, TimeProvider? timeProvider = null)
    {
        if (ratePerSecond <= 0)
        {
            throw new ArgumentOutOfRangeException(nameof(ratePerSecond), "Must be greater than zero.");
        }

        if (capacity < 1)
        {
            throw new ArgumentOutOfRangeException(nameof(capacity), "Must be at least 1.");
        }

        _ratePerSecond = ratePerSecond;
        _capacity = capacity;
        _timeProvider = timeProvider ?? TimeProvider.System;
        _tokens = capacity;
        _lastTimestamp = _timeProvider.GetTimestamp();
    }

    public async ValueTask WaitAsync(CancellationToken cancellationToken)
    {
        while (true)
        {
            var delay = TryTake();
            if (delay == TimeSpan.Zero)
            {
                return;
            }

            await Task.Delay(delay, _timeProvider, cancellationToken);
        }
    }

    private TimeSpan TryTake()
    {
        lock (_gate)
        {
            Refill();
            if (_tokens >= 1)
            {
                _tokens -= 1;
                return TimeSpan.Zero;
            }

            return TimeSpan.FromSeconds((1 - _tokens) / _ratePerSecond);
        }
    }

    private void Refill()
    {
        var now = _timeProvider.GetTimestamp();
        var elapsed = _timeProvider.GetElapsedTime(_lastTimestamp, now);
        _lastTimestamp = now;
        _tokens = Math.Min(_capacity, _tokens + elapsed.TotalSeconds * _ratePerSecond);
    }
}
