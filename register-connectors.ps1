# Registers (or replaces) both connectors from Windows PowerShell.
# Run from the cdc_project folder after the Docker stack is running.

$ErrorActionPreference = 'Stop'
$connectUrl = 'http://localhost:8083'

Write-Host 'Waiting for Kafka Connect to be ready...'
do {
    try {
        Invoke-RestMethod -Uri "$connectUrl/connectors" -Method Get | Out-Null
        $ready = $true
    }
    catch {
        Start-Sleep -Seconds 2
    }
} while (-not $ready)

foreach ($connector in @('sqlserver-source', 'postgres-sink')) {
    $config = Get-Content -Raw "connectors/$connector.json"
    $existing = Invoke-RestMethod -Uri "$connectUrl/connectors" -Method Get

    if ($existing -contains $connector) {
        Write-Host "Replacing $connector..."
        $body = (ConvertFrom-Json $config).config | ConvertTo-Json -Depth 20
        Invoke-RestMethod -Uri "$connectUrl/connectors/$connector/config" -Method Put -ContentType 'application/json' -Body $body | Out-Null
    }
    else {
        Write-Host "Registering $connector..."
        Invoke-RestMethod -Uri "$connectUrl/connectors" -Method Post -ContentType 'application/json' -Body $config | Out-Null
    }
}

Write-Host "`nConnector status:"
foreach ($connector in @('sqlserver-source', 'postgres-sink')) {
    Invoke-RestMethod -Uri "$connectUrl/connectors/$connector/status" -Method Get | ConvertTo-Json -Depth 10
}
