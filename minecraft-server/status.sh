#!/bin/bash
# status.sh - Verifica o status do servidor Minecraft Fabric

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

PID_FILE="$SERVER_DIR/server.pid"
PLAYIT_PID_FILE="$SERVER_DIR/playit/playit.pid"
PLAYIT_LOG_FILE="$SERVER_DIR/logs/playit.log"

if [ -f "$PID_FILE" ]; then
    SERVER_PID=$(cat "$PID_FILE")
    if kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "✅ Servidor está em execução (PID: $SERVER_PID)"
        echo "   Diretório: $SERVER_DIR"
        # Mostra uso de CPU e memória se disponível
        if command -v ps &>/dev/null; then
            ps -p "$SERVER_PID" -o %cpu,%mem,etime 2>/dev/null | tail -1 | while read cpu mem etime; do
                echo "   CPU: ${cpu}%  Memória: ${mem}%  Tempo de execução: ${etime}"
            done
        fi
        exit 0
    else
        echo "❌ Servidor não está em execução (PID inválido: $SERVER_PID)"
        rm -f "$PID_FILE"
        exit 1
    fi
else
    # Verifica se há algum processo do servidor rodando sem PID file
    SERVER_PID=$(pgrep -f "fabric-server-launch.jar" 2>/dev/null | head -1)
    if [ -n "$SERVER_PID" ]; then
        echo "⚠️  Servidor em execução sem arquivo de PID (PID: $SERVER_PID)"
        echo "   Recomenda-se usar ./start.sh para gerenciar corretamente."
        exit 0
    fi
    echo "❌ Servidor não está em execução."
    exit 1
fi

# Verifica o agente Playit.gg
echo ""
echo "🌐 Status do Playit.gg (túnel público):"
if [ -f "$PLAYIT_PID_FILE" ]; then
    PLAYIT_PID=$(cat "$PLAYIT_PID_FILE")
    if kill -0 "$PLAYIT_PID" 2>/dev/null; then
        echo "   ✅ Agente Playit.gg está em execução (PID: $PLAYIT_PID)"
        if [ -f "$PLAYIT_LOG_FILE" ]; then
            # Procura por endereço público nos logs
            PUBLIC_ADDR=$(grep -oiE '[a-zA-Z0-9-]+\.playit\.gg' "$PLAYIT_LOG_FILE" 2>/dev/null | tail -1)
            if [ -n "$PUBLIC_ADDR" ]; then
                echo "   📎 Endereço público: $PUBLIC_ADDR"
            else
                echo "   📎 Endereço público: aguardando o agente exibir (verifique ./console.sh ou logs/playit.log)"
            fi
        fi
    else
        echo "   ❌ Agente Playit.gg não está em execução (PID inválido)"
        rm -f "$PLAYIT_PID_FILE"
    fi
else
    PLAYIT_PID=$(pgrep -f "/playit/playit" 2>/dev/null | head -1)
    if [ -n "$PLAYIT_PID" ]; then
        echo "   ⚠️  Agente Playit.gg em execução sem arquivo de PID (PID: $PLAYIT_PID)"
        if [ -f "$PLAYIT_LOG_FILE" ]; then
            PUBLIC_ADDR=$(grep -oiE '[a-zA-Z0-9-]+\.playit\.gg' "$PLAYIT_LOG_FILE" 2>/dev/null | tail -1)
            if [ -n "$PUBLIC_ADDR" ]; then
                echo "   📎 Endereço público: $PUBLIC_ADDR"
            fi
        fi
    else
        echo "   ❌ Agente Playit.gg não está em execução."
        echo "      Execute './start.sh' para iniciá-lo (requer o agente baixado)."
    fi
fi
