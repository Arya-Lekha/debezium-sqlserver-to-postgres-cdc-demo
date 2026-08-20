# Performs an end-to-end INSERT, UPDATE, and DELETE verification.
# Run after the stack, database setup, and both connectors are running.

$ErrorActionPreference = 'Stop'

$testId = 9001
$connectUrl = 'http://localhost:8083'
$timeoutSeconds = 30

function Invoke-SqlServerQuery([string] $query) {
    & docker exec -i sqlserver /opt/mssql-tools18/bin/sqlcmd `
        -S localhost -U sa -P 'Passw0rd!' -C -d testdb -b -Q $query
    if ($LASTEXITCODE -ne 0) { throw "SQL Server command failed: $query" }
}

function Get-PostgresValue([string] $query) {
    $value = & docker exec postgres psql -U postgres -d targetdb -tA -c $query
    if ($LASTEXITCODE -ne 0) { throw "PostgreSQL query failed: $query" }
    return ($value | Out-String).Trim()
}

function Wait-ForCondition([string] $description, [scriptblock] $condition) {
    $deadline = (Get-Date).AddSeconds($timeoutSeconds)
    do {
        if (& $condition) {
            Write-Host "PASS: $description" -ForegroundColor Green
            return
        }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $deadline)

    throw "FAIL: Timed out after $timeoutSeconds seconds waiting for $description"
}

foreach ($connector in 'sqlserver-source', 'postgres-sink') {
    $status = Invoke-RestMethod -Uri "$connectUrl/connectors/$connector/status"
    if ($status.connector.state -ne 'RUNNING' -or
        ($status.tasks | Where-Object { $_.state -ne 'RUNNING' })) {
        throw "Connector $connector is not fully RUNNING: $($status | ConvertTo-Json -Depth 10)"
    }
}

# Clean up only this script's fixed test row if a previous interrupted run left it behind.
Invoke-SqlServerQuery "DELETE FROM dbo.customers WHERE id = $testId;"
Wait-ForCondition "test row is absent before the test" {
    (Get-PostgresValue "SELECT count(*) FROM customers WHERE id = $testId;") -eq '0'
}

Invoke-SqlServerQuery "INSERT INTO dbo.customers (id, name, email) VALUES ($testId, 'CDC Verification', 'insert@example.com');"
Wait-ForCondition 'INSERT replicated to PostgreSQL' {
    (Get-PostgresValue "SELECT email FROM customers WHERE id = $testId;") -eq 'insert@example.com'
}

Invoke-SqlServerQuery "UPDATE dbo.customers SET email = 'updated@example.com', updated_at = GETDATE() WHERE id = $testId;"
Wait-ForCondition 'UPDATE replicated to PostgreSQL' {
    (Get-PostgresValue "SELECT email FROM customers WHERE id = $testId;") -eq 'updated@example.com'
}

Invoke-SqlServerQuery "DELETE FROM dbo.customers WHERE id = $testId;"
Wait-ForCondition 'DELETE replicated to PostgreSQL' {
    (Get-PostgresValue "SELECT count(*) FROM customers WHERE id = $testId;") -eq '0'
}

Write-Host "`nCDC verification completed: INSERT, UPDATE, and DELETE all replicated." -ForegroundColor Green
