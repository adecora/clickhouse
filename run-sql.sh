#!/bin/bash
# Script to execute SQL files against ClickHouse
# Usage: ./run-sql.sh <sql-file>

set -e

CLICKHOUSE_HOST="${CLICKHOUSE_HOST:-localhost}"
CLICKHOUSE_PORT="${CLICKHOUSE_PORT:-8123}"
CLICKHOUSE_USER="${CLICKHOUSE_USER:-default}"
CLICKHOUSE_PASSWORD="${CLICKHOUSE_PASSWORD:-}"

if [ $# -eq 0 ]; then
    echo "Usage: $0 <sql-file>"
    echo ""
    echo "Example:"
    echo "  $0 sql/example.sql"
    echo ""
    echo "Available SQL files:"
    find sql -name "*.sql" 2>/dev/null | sort || echo "  No SQL files found in sql/ directory"
    exit 1
fi

SQL_FILE="$1"

if [ ! -f "$SQL_FILE" ]; then
    echo "Error: File '$SQL_FILE' not found"
    exit 1
fi

echo "Executing SQL file: $SQL_FILE"
echo "ClickHouse: http://$CLICKHOUSE_HOST:$CLICKHOUSE_PORT"
echo "---"

# Execute SQL file using curl
curl -s \
    --user "$CLICKHOUSE_USER:$CLICKHOUSE_PASSWORD" \
    --data-binary @"$SQL_FILE" \
    "http://$CLICKHOUSE_HOST:$CLICKHOUSE_PORT/"

echo ""
echo "---"
echo "✓ SQL file executed successfully"
