# Build from the repository root: docker build -f src/Producer/Dockerfile .
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY src/Producer/Producer.csproj src/Producer/
RUN dotnet restore src/Producer/Producer.csproj
COPY src/Producer/ src/Producer/
RUN dotnet publish src/Producer/Producer.csproj -c Release -o /app/publish --no-restore /p:UseAppHost=false

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080
COPY --from=build /app/publish .
USER $APP_UID
ENTRYPOINT ["dotnet", "Producer.dll"]
