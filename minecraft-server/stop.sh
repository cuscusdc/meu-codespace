#!/bin/bash
# stop.sh - Para o servidor Minecraft Fabric graciosamente

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

PID_FILE="$SERVER_DIR/server.pid"
PLAYIT_PID_FILE="$SERVER_DIR/playit/playit.pid"

# Verifica se o servidor está rodando
SERVER_RUNNING=false
SERVER_PID=""

if [ -f "$PID_FILE" ]; then
    SERVER_PID=$(cat "$PID_FILE")
    if kill -0 "$SERVER_PID" 2>/dev/null; then
        SERVER_RUNNING=true
    else
        rm -f "$PID_FILE"
    fi
fi

if [ "$SERVER_RUNNING" = false ]; then
    # Tenta encontrar o processo por nome
    SERVER_PID=$(pgrep -f "fabric-server-launch.jar" 2>/dev/null | head -1)
    if [ -n "$SERVER_PID" ]; then
        echo "⚠️  Servidor em execução sem arquivo de PID (PID: $SERVER_PID)"
        echo "   Recomenda-se usar ./start.sh para gerenciar corretamente."
    else
        echo "✅ Nenhum servidor em execução encontrado."
    fi
else
    echo "🛑 Parando o servidor (PID: $SERVER_PID)..."

    # Envia comando stop
    if command -v tmux &>/dev/null; then
        tmux send-keys -t minecraft "stop" Enter 2>/dev/null || kill "$SERVER_PID" 2>/dev/null
    else
        kill "$SERVER_PID" 2>/dev/null
    fi

    # Aguarda até 30 segundos para encerramento gracioso
    for i in $(seq 1 30); do
        if ! kill -0 "$SERVER_PID" 2>/dev/null; then
            echo "✅ Servidor parado com sucesso."
            rm -f "$PID_FILE"
            break
        fi
        sleep 1
    done

    if kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "⚠️  Servidor não parou graciosamente. Forçando encerramento..."
        kill -9 "$SERVER_PID" 2>/dev/null
        rm -f "$PID_FILE"
        echo "✅ Servidor forçado a parar."
    fi
fi

# Para o agente Playit.gg se estiver rodando
PLAYIT_RUNNING=false
PLAYIT_PID=""

if [ -f "$PLAYIT_PID_FILE" ]; then
    PLAYIT_PID=$(cat "$PLAYIT_PID_FILE")
    if kill -0 "$PLAYIT_PID" 2>/dev/null; then
        PLAYIT_RUNNING=true
    else
        rm -f "$PLAYIT_PID_FILE"
    fi
fi

if [ "$PLAYIT_RUNNING" = false ]; then
    PLAYIT_PID=$(pgrep -f "/playit/playit" 2>/dev/null | head -1)
    if [ -n "$PLAYIT_PID" ]; then
        PLAYIT_RUNNING=true
    fi
fi

if [ "$PLAYIT_RUNNING" = true ]; then
    echo "🛑 Parando o agente Playit.gg (PID: $PLAYIT_PID)..."
    kill "$PLAYIT_PID" 2>/dev/null
    sleep 2
    if kill -0 "$PLAYIT_PID" 2>/dev/null; then
        kill -9 "$PLAYIT_PID" 2>/dev/null
    fi
    echo "✅ Agente Playit.gg parado."
    rm -f "$PLAYIT_PID_FILE"
fi
