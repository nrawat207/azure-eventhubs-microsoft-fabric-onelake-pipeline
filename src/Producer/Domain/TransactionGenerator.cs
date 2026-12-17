using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Producer.Domain;

public sealed record Transaction(
    string SchemaVersion,
    string TransactionId,
    string EventTimeUtc,
    string AccountToken,
    string MerchantId,
    long AmountMinor,
    string Currency,
    string Channel,
    string Status,
    string CountryCode);

public sealed record GeneratedEvent(string PartitionKey, byte[] Body, bool IsIntentionallyInvalid);

public sealed class TransactionGenerator
{
    private const int AccountPoolSize = 10_000;
    private const int MerchantPoolSize = 500;

    private static readonly string[] Currencies = ["INR", "USD", "EUR", "GBP", "SGD"];
    private static readonly string[] Channels = ["UPI", "CARD", "NEFT", "IMPS", "ATM"];
    private static readonly string[] Statuses = ["APPROVED", "DECLINED", "PENDING", "REVERSED"];
    private static readonly string[] Countries = ["IN", "US", "GB", "SG", "DE"];

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);

    private readonly Random _random;
    private readonly string[] _accountTokens;
    private readonly double _invalidFraction;

    public TransactionGenerator(int? seed = null, double invalidFraction = 0)
    {
        if (invalidFraction is < 0 or > 1)
        {
            throw new ArgumentOutOfRangeException(nameof(invalidFraction), "Must be between 0 and 1.");
        }

        _random = seed is null ? new Random() : new Random(seed.Value);
        _invalidFraction = invalidFraction;
        _accountTokens = BuildAccountTokens(AccountPoolSize);
    }

    public GeneratedEvent Next(DateTimeOffset utcNow)
    {
        var accountToken = _accountTokens[_random.Next(_accountTokens.Length)];
        var transaction = new Transaction(
            SchemaVersion: "1.0",
            TransactionId: Guid.NewGuid().ToString(),
            EventTimeUtc: utcNow.UtcDateTime.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", CultureInfo.InvariantCulture),
            AccountToken: accountToken,
            MerchantId: $"MRC-{_random.Next(MerchantPoolSize):D4}",
            AmountMinor: _random.NextInt64(100, 5_000_001),
            Currency: Currencies[_random.Next(Currencies.Length)],
            Channel: Channels[_random.Next(Channels.Length)],
            Status: Statuses[_random.Next(Statuses.Length)],
            CountryCode: Countries[_random.Next(Countries.Length)]);

        var isInvalid = _invalidFraction > 0 && _random.NextDouble() < _invalidFraction;
        if (isInvalid)
        {
            transaction = Corrupt(transaction);
        }

        return new GeneratedEvent(
            PartitionKey: transaction.AccountToken,
            Body: JsonSerializer.SerializeToUtf8Bytes(transaction, JsonOptions),
            IsIntentionallyInvalid: isInvalid);
    }

    private Transaction Corrupt(Transaction transaction)
    {
        return _random.Next(3) switch
        {
            0 => transaction with { Currency = transaction.Currency.ToLowerInvariant() },
            1 => transaction with { AmountMinor = -_random.NextInt64(1, 1_000) },
            _ => transaction with { AccountToken = "not-a-sha256-token" },
        };
    }

    private static string[] BuildAccountTokens(int count)
    {
        var tokens = new string[count];
        for (var i = 0; i < count; i++)
        {
            var hash = SHA256.HashData(Encoding.UTF8.GetBytes($"SYN-ACC-{i:D8}"));
            tokens[i] = Convert.ToHexString(hash).ToLowerInvariant();
        }

        return tokens;
    }
}
