#!/bin/bash
# restart.sh - Reinicia todos os serviços do CUSCUSDC Survival

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

echo "🔄 Reiniciando todos os serviços do CUSCUSDC Survival..."
echo ""

# Para todos os serviços
"$SERVER_DIR/stop.sh"

# Aguarda um pouco para garantir que tudo foi encerrado
sleep 3

# Inicia todos os serviços
"$SERVER_DIR/start.sh"
