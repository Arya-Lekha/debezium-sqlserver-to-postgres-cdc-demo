# Status Report: Real-Time CDC Pipeline

**SQL Server -> PostgreSQL with Debezium and Apache Kafka Connect**  
**Prepared:** August 20, 2026  
**Handoff:** Sanad and Devesh

## 1. Executive Summary

This project implements a local, runnable change-data-capture pipeline that streams row-level changes from SQL Server to PostgreSQL in near real time. It uses Debezium's transaction-log-based approach, Kafka topics for transport, and the Debezium JDBC sink for PostgreSQL replication.

The complete stack runs through Docker Compose:

- SQL Server 2019 as the source database with CDC enabled
- Debezium SQL Server source connector
- Apache Kafka and Kafka Connect
- Debezium JDBC sink connector
- PostgreSQL 15 as the target database

## 2. Data Mapping

| SQL Server source | Kafka topic | PostgreSQL target |
| --- | --- | --- |
| `dbo.customers` (`id`, `name`, `email`, `updated_at`) | `server1.testdb.dbo.customers` | `customers` |
| `dbo.orders` (`order_id`, `customer_id`, `product`, `amount`, `order_date`) | `server1.testdb.dbo.orders` | `orders` |

## 3. Connector Health

The project registers two connectors:

| Connector | Type | Expected state |
| --- | --- | --- |
| `sqlserver-source` | Source | `RUNNING` |
| `postgres-sink` | Sink | `RUNNING` |

Connector health is checked automatically by `verify-cdc.ps1` before data verification begins.

## 4. Verification

The repository includes an end-to-end verification script that uses an isolated test row (`id = 9001`) and waits for each change to arrive in PostgreSQL. It verifies:

1. INSERT from SQL Server to PostgreSQL
2. UPDATE from SQL Server to PostgreSQL
3. DELETE from SQL Server and removal from PostgreSQL

Run the full verification after Docker, database setup, and connector registration:

```powershell
cd cdc_project
docker compose up -d --build
Get-Content -Raw sql/01_setup_sqlserver.sql | docker exec -i sqlserver /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P 'Passw0rd!' -C
.\register-connectors.ps1
.\verify-cdc.ps1
```

The expected final message is:

```text
CDC verification completed: INSERT, UPDATE, and DELETE all replicated.
```

**Current environment note:** the verification script is ready, but a live run requires Docker Desktop's Linux engine to be running. The local Docker check currently reports that the Docker API is unavailable.

## 5. Demo Walkthrough

After setup, changes can be made in SQL Server and checked in PostgreSQL. The commands are documented in [README.md](README.md), including INSERT, UPDATE, DELETE, and optional raw Kafka event monitoring.

## 6. Alignment With Reference Material

The architecture matches the standard Debezium and Kafka Connect CDC pattern: a source connector reads database log changes, Kafka transports the events, and a sink connector applies them to the target database.

Dynamics 365 CRM is a separate integration scenario. Because Dataverse is a managed SaaS platform, its data would require an API-based integration or a dedicated replication tool rather than direct transaction-log CDC. That work would also require Entra ID app registration and API credentials.

## 7. Proposed Production Monitoring

A lightweight monitoring view could expose:

- Connector status from `/connectors/{name}/status`
- Replication lag
- Source and target row counts
- Recent Kafka Connect errors and retries

This can be added later without changing the core CDC pipeline.

## 8. Next Steps

- Start Docker Desktop and run `verify-cdc.ps1` to close out live INSERT, UPDATE, and DELETE verification.
- Walk through one live change of each type for the final demo.
- Share this report and the repository with Sanad and Devesh for review.
- Treat Dynamics 365 CRM replication as a separate follow-up scope item if required.
