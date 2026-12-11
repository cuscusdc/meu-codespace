#!/bin/bash
# console.sh - Acessa o console do servidor Minecraft Fabric
# Nota: Como tmux não está disponível no Codespaces, este script
# exibe os logs em tempo real usando tail -f.

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

LOG_FILE="$SERVER_DIR/logs/server.log"

if [ ! -f "$LOG_FILE" ]; then
    echo "❌ Arquivo de log não encontrado: $LOG_FILE"
    echo "   Inicie o servidor primeiro com ./start.sh"
    exit 1
fi

echo "📋 Console do servidor CUSCUSDC Survival"
echo "   Arquivo de log: $LOG_FILE"
echo "   Pressione Ctrl+C para sair (o servidor continua rodando)"
echo "----------------------------------------"

# Se o servidor estiver rodando, segue os logs; senão, mostra o último conteúdo
if [ -f "$SERVER_DIR/server.pid" ]; then
    SERVER_PID=$(cat "$SERVER_DIR/server.pid")
    if kill -0 "$SERVER_PID" 2>/dev/null; then
        tail -f "$LOG_FILE"
    else
        echo "⚠️  Servidor não está em execução. Mostrando últimos logs:"
        tail -50 "$LOG_FILE"
    fi
else
    tail -50 "$LOG_FILE"
fi
