#!/bin/bash
# Script to install ClickHouse client in the devcontainer

set -e

echo "→ Installing ClickHouse client..."

# Create temp directory for download
TEMP_DIR=$(mktemp -d)
cd "$TEMP_DIR"

# Download clickhouse client
curl https://clickhouse.com/ | sh

# Install it (this decompresses and installs properly)
sudo ./clickhouse install

# Cleanup
cd /workspace
rm -rf "$TEMP_DIR"

echo "✓ ClickHouse client installed"

# Add TMPDIR to bashrc to fix decompression permissions
if ! grep -q "export TMPDIR=/tmp" /home/vscode/.bashrc; then
    echo 'export TMPDIR=/tmp' >> /home/vscode/.bashrc
    echo "✓ TMPDIR configured in .bashrc"
fi

# Export for current session
export TMPDIR=/tmp

# Wait for ClickHouse server to be ready
echo "→ Waiting for ClickHouse server to be ready..."
MAX_RETRIES=30
RETRY_COUNT=0

until curl -s http://clickhouse:8123/ping > /dev/null 2>&1; do
    RETRY_COUNT=$((RETRY_COUNT + 1))
    if [ $RETRY_COUNT -ge $MAX_RETRIES ]; then
        echo "✗ ClickHouse server did not start in time"
        echo "  Try checking logs: docker logs clickhouse-devcontainer-clickhouse-1"
        exit 1
    fi
    echo "  Waiting... ($RETRY_COUNT/$MAX_RETRIES)"
    sleep 2
done

echo "✓ ClickHouse server is ready!"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  ClickHouse DevContainer Ready"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Quick start:"
echo "  ./setup.sh                                      # Setup database"
echo "  clickhouse-client --host clickhouse --port 9000 # Connect to ClickHouse"
echo ""
echo "Test connection:"
clickhouse-client --host clickhouse --port 9000 --query "SELECT version()" || echo "  (Connection test failed - try running setup.sh manually)"
echo ""
