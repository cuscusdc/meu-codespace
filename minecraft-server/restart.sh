#!/bin/bash
# restart.sh - Reinicia o servidor Minecraft Fabric

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

echo "🔄 Reiniciando o servidor..."
"$SERVER_DIR/stop.sh"
sleep 2
"$SERVER_DIR/start.sh"
