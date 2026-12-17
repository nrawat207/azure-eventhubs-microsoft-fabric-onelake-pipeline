using System.Text.Json;
using System.Text.Json.Nodes;
using Json.Schema;
using Producer.Domain;

namespace Producer.Tests;

public sealed class TransactionGeneratorTests
{
    private static readonly JsonSchema Contract = JsonSchema.FromFile(
        Path.Combine(AppContext.BaseDirectory, "transaction.v1.schema.json"));

    private static readonly DateTimeOffset FixedTime = new(2026, 1, 15, 10, 30, 0, TimeSpan.Zero);

    [Fact]
    public void GeneratedEvents_ConformToContract_AndUsePartitionKeyFromAccountToken()
    {
        var generator = new TransactionGenerator(seed: 42);

        for (var i = 0; i < 500; i++)
        {
            var evt = generator.Next(FixedTime);
            using var doc = JsonDocument.Parse(evt.Body);
            var node = JsonNode.Parse(evt.Body);

            Assert.True(Contract.Evaluate(doc.RootElement).IsValid, $"Event {i} violates the contract.");
            Assert.False(evt.IsIntentionallyInvalid);
            Assert.Equal(node!["accountToken"]!.GetValue<string>(), evt.PartitionKey);
            Assert.True(evt.Body.Length < 1024, "Event body must stay under 1 KB.");
        }
    }

    [Fact]
    public void IntentionallyInvalidEvents_AreRejectedByContract()
    {
        var generator = new TransactionGenerator(seed: 7, invalidFraction: 1);

        for (var i = 0; i < 200; i++)
        {
            var evt = generator.Next(FixedTime);
            using var doc = JsonDocument.Parse(evt.Body);

            Assert.True(evt.IsIntentionallyInvalid);
            Assert.False(Contract.Evaluate(doc.RootElement).IsValid, $"Event {i} should violate the contract.");
        }
    }

    [Fact]
    public void SameSeed_ProducesSameAccountSequence()
    {
        var first = new TransactionGenerator(seed: 99);
        var second = new TransactionGenerator(seed: 99);

        for (var i = 0; i < 100; i++)
        {
            Assert.Equal(first.Next(FixedTime).PartitionKey, second.Next(FixedTime).PartitionKey);
        }
    }

    [Theory]
    [InlineData(-0.1)]
    [InlineData(1.1)]
    public void InvalidFraction_OutsideZeroToOne_Throws(double invalidFraction)
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => new TransactionGenerator(invalidFraction: invalidFraction));
    }
}
