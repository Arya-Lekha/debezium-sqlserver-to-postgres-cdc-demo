# CDC Demo — SQL Server → PostgreSQL via Debezium

A working, runnable demo. Streams row-level changes from SQL Server into
PostgreSQL in real time, using Debezium + Kafka Connect — no polling, no
custom sync code.

See [STATUS-REPORT.md](STATUS-REPORT.md) for the implementation summary,
verification status, and handoff notes.

## What's in this folder

```
docker-compose.yml         # the full stack: SQL Server, Postgres, Kafka, Kafka Connect
Dockerfile.connect         # adds the Debezium JDBC sink connector to Kafka Connect
sql/01_setup_sqlserver.sql # creates the sample DB/tables and enables CDC
sql/02_demo_changes.sql    # INSERT/UPDATE/DELETE statements to run live during the demo
connectors/sqlserver-source.json  # Debezium source connector config
connectors/postgres-sink.json     # Debezium JDBC sink connector config
register-connectors.ps1    # registers both connectors from Windows PowerShell
```

## 1. Start the stack

```powershell
docker compose up -d --build
```

Give it 30-60 seconds for SQL Server and Kafka to finish starting.

## 2. Set up the sample database

```powershell
Get-Content -Raw sql/01_setup_sqlserver.sql | docker exec -i sqlserver /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P 'Passw0rd!' -C
```

This creates `testdb`, enables CDC, creates `dbo.customers` and `dbo.orders`,
and seeds a few rows.

## 3. Register the Debezium connectors

```powershell
.\register-connectors.ps1
```

This registers:
- **`sqlserver-source`** — reads the SQL Server transaction log and publishes
  change events to Kafka topics `server1.testdb.dbo.customers` and `server1.testdb.dbo.orders`
- **`postgres-sink`** — consumes those topics and writes/updates/deletes rows
  in PostgreSQL, auto-creating the `customers` and `orders` tables

## 4. Confirm data landed in PostgreSQL

```bash
docker exec -it postgres psql -U postgres -d targetdb -c "SELECT * FROM customers;"
docker exec -it postgres psql -U postgres -d targetdb -c "SELECT * FROM orders;"
```

You should see the same 3 customers and 2 orders that were seeded in SQL Server.

## 5. Fully verify INSERT, UPDATE, and DELETE

After setup and connector registration, run:

```powershell
.\verify-cdc.ps1
```

The script verifies both connector tasks are `RUNNING`, then uses an isolated
test row (`id = 9001`) to prove INSERT, UPDATE, and DELETE in turn. For every
operation it polls PostgreSQL for up to 30 seconds, avoiding false failures
from querying before CDC propagation completes. It exits with an error if a
change does not arrive and removes only its own test row.

## 6. Run the live demo

Open a second terminal so you can run SQL Server statements and immediately
check PostgreSQL after each one.

```powershell
# INSERT a new customer
docker exec -i sqlserver /opt/mssql-tools18/bin/sqlcmd `
  -S localhost -U sa -P 'Passw0rd!' -C -d testdb -Q `
  "INSERT INTO dbo.customers (id, name, email) VALUES (4, 'Sanad Varma', 'sanad@example.com');"

# check it landed
docker exec -it postgres psql -U postgres -d targetdb -c "SELECT * FROM customers WHERE id = 4;"
```

```powershell
# UPDATE an existing customer
docker exec -i sqlserver /opt/mssql-tools18/bin/sqlcmd `
  -S localhost -U sa -P 'Passw0rd!' -C -d testdb -Q `
  "UPDATE dbo.customers SET email = 'anjali.nair@example.com' WHERE id = 1;"

docker exec -it postgres psql -U postgres -d targetdb -c "SELECT * FROM customers WHERE id = 1;"
```

```powershell
# DELETE a customer
docker exec -i sqlserver /opt/mssql-tools18/bin/sqlcmd `
  -S localhost -U sa -P 'Passw0rd!' -C -d testdb -Q `
  "DELETE FROM dbo.customers WHERE id = 2;"

docker exec -it postgres psql -U postgres -d targetdb -c "SELECT * FROM customers WHERE id = 2;"
```

Each change should appear in PostgreSQL within about a second — that's the
whole point of log-based CDC over polling.

## 7. (Optional) Watch the raw Kafka events

To show the underlying change stream, not just the end result in Postgres:

```powershell
docker exec -it kafka /kafka/bin/kafka-console-consumer.sh \
  --bootstrap-server localhost:9092 \
  --topic server1.testdb.dbo.customers \
  --from-beginning
```

Each line is a JSON change event with `before`, `after`, and `op`
(`c`=create, `u`=update, `d`=delete).

## 8. Tear down

```bash
docker compose down -v
```

## Notes / gotchas

- SQL Server Agent must be running (`MSSQL_AGENT_ENABLED: "true"` is already
  set in `docker-compose.yml`) — CDC capture jobs depend on it.
- SQL Server **Express** edition does not support CDC; this uses the
  Developer image, which is free for non-production use.
- The JDBC sink connector isn't bundled in the base `debezium/connect`
  image — `Dockerfile.connect` downloads and adds it during build.
- Every table replicated needs a primary key for `upsert` mode to work.
