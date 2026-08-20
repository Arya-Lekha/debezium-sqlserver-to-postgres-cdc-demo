#!/usr/bin/env bash
# Registers the source and sink connectors with Kafka Connect.
# Run this after `docker compose up -d` and once all containers are healthy.

set -e

CONNECT_URL="http://localhost:8083"

echo "Waiting for Kafka Connect to be ready..."
until curl -s "$CONNECT_URL/connectors" > /dev/null; do
  sleep 2
done

echo "Registering SQL Server source connector..."
curl -s -X POST "$CONNECT_URL/connectors" \
  -H "Content-Type: application/json" \
  -d @connectors/sqlserver-source.json | python3 -m json.tool

echo ""
echo "Registering PostgreSQL sink connector..."
curl -s -X POST "$CONNECT_URL/connectors" \
  -H "Content-Type: application/json" \
  -d @connectors/postgres-sink.json | python3 -m json.tool

echo ""
echo "Connector status:"
curl -s "$CONNECT_URL/connectors/sqlserver-source/status" | python3 -m json.tool
curl -s "$CONNECT_URL/connectors/postgres-sink/status" | python3 -m json.tool

echo ""
echo "Done. Both connectors registered."
