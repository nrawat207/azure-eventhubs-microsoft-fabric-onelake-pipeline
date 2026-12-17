using Microsoft.Extensions.Time.Testing;
using Producer.Messaging;

namespace Producer.Tests;

public sealed class TokenBucketTests
{
    [Fact]
    public async Task BurstUpToCapacity_CompletesWithoutWaiting()
    {
        var time = new FakeTimeProvider();
        var bucket = new TokenBucket(ratePerSecond: 10, capacity: 3, timeProvider: time);

        var burst = Enumerable.Range(0, 3).Select(_ => bucket.WaitAsync(CancellationToken.None).AsTask());

        await Task.WhenAll(burst).WaitAsync(TimeSpan.FromSeconds(5));
    }

    [Fact]
    public async Task CallAfterBurst_WaitsUntilTokenRefills()
    {
        var time = new FakeTimeProvider();
        var bucket = new TokenBucket(ratePerSecond: 10, capacity: 3, timeProvider: time);
        for (var i = 0; i < 3; i++)
        {
            await bucket.WaitAsync(CancellationToken.None);
        }

        var waiting = bucket.WaitAsync(CancellationToken.None).AsTask();
        time.Advance(TimeSpan.FromMilliseconds(50));
        Assert.False(waiting.IsCompleted, "A token must not be available before 100 ms at 10 per second.");

        time.Advance(TimeSpan.FromMilliseconds(100));
        await waiting.WaitAsync(TimeSpan.FromSeconds(5));
    }

    [Theory]
    [InlineData(0, 1)]
    [InlineData(-5, 1)]
    [InlineData(10, 0.5)]
    public void InvalidParameters_Throw(double rate, double capacity)
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => new TokenBucket(rate, capacity));
    }
}
