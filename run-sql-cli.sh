#!/bin/bash
# Script to execute SQL files against ClickHouse using clickhouse-client
# Usage: ./run-sql-cli.sh <sql-file>

set -e

CLICKHOUSE_HOST="${CLICKHOUSE_HOST:-clickhouse}"
CLICKHOUSE_PORT="${CLICKHOUSE_PORT:-9000}"
CLICKHOUSE_USER="${CLICKHOUSE_USER:-default}"
CLICKHOUSE_PASSWORD="${CLICKHOUSE_PASSWORD:-}"

if [ $# -eq 0 ]; then
    echo "Usage: $0 <sql-file>"
    echo ""
    echo "Example:"
    echo "  $0 sql/example.sql"
    echo ""
    echo "Or run interactive mode:"
    echo "  clickhouse-client --host localhost --port 9000"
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
echo "ClickHouse: $CLICKHOUSE_HOST:$CLICKHOUSE_PORT (Native Protocol)"
echo "---"

# Execute SQL file using clickhouse-client
clickhouse-client \
    --host="$CLICKHOUSE_HOST" \
    --port="$CLICKHOUSE_PORT" \
    --user="$CLICKHOUSE_USER" \
    --multiquery < "$SQL_FILE"
    # --password="$CLICKHOUSE_PASSWORD" \

echo ""
echo "---"
echo "✓ SQL file executed successfully"
