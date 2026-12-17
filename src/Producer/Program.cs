using Azure.Core;
using Azure.Identity;
using OpenTelemetry.Metrics;
using OpenTelemetry.Resources;
using Producer.Configuration;
using Producer.Health;
using Producer.Messaging;
using Producer.Telemetry;
using Producer.Workers;

var builder = WebApplication.CreateBuilder(args);

builder.Services
    .AddOptions<ProducerOptions>()
    .Bind(builder.Configuration.GetSection(ProducerOptions.SectionName))
    .ValidateDataAnnotations()
    .ValidateOnStart();

builder.Services.AddSingleton<TokenCredential>(_ => new DefaultAzureCredential());
builder.Services.AddSingleton<ProducerTelemetry>();
builder.Services.AddSingleton<ProducerHealth>();
builder.Services.AddSingleton<EventHubClientFactory>();
builder.Services.AddHostedService<ProducerWorker>();
builder.Services.AddHealthChecks().AddCheck<ProducerHealth>("producer");

builder.Services
    .AddOpenTelemetry()
    .ConfigureResource(resource => resource.AddService("producer"))
    .WithMetrics(metrics =>
    {
        metrics.AddMeter(ProducerTelemetry.MeterName).AddRuntimeInstrumentation();
        if (!string.IsNullOrWhiteSpace(builder.Configuration["OTEL_EXPORTER_OTLP_ENDPOINT"]))
        {
            metrics.AddOtlpExporter();
        }
    });

var app = builder.Build();

app.MapHealthChecks("/healthz");

app.Run();
