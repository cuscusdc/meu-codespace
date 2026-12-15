#!/bin/bash
# stop.sh - Para todos os serviços do CUSCUSDC Survival graciosamente

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

# Arquivos de PID e caminhos
SERVER_PID_FILE="$SERVER_DIR/server.pid"
PLAYITD_PID_FILE="$SERVER_DIR/playit/playitd.pid"
WATCHER_PID_FILE="$SERVER_DIR/backup-watcher.pid"
RECOVERY_PID_FILE="$SERVER_DIR/recovery.pid"
FIFO_FILE="$SERVER_DIR/server.fifo"
LOG_FILE="$SERVER_DIR/logs/server.log"
MANUAL_SHUTDOWN_MARKER="$SERVER_DIR/.manual_shutdown"

# Função para verificar se um PID está ativo
is_running() {
    local pid="$1"
    [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null
}

# Função para enviar comando ao Minecraft via FIFO
mc_command() {
    local cmd="$1"
    if [ -p "$FIFO_FILE" ]; then
        echo "$cmd" > "$FIFO_FILE"
        return 0
    else
        return 1
    fi
}

echo "🛑 Parando todos os serviços do CUSCUSDC Survival..."
echo ""

# Cria marcador de desligamento manual para impedir reinicialização automática
touch "$MANUAL_SHUTDOWN_MARKER"
echo "[$(date '+%Y-%m-%d %H:%M:%S')] [STOP] Desligamento manual iniciado. Marcador criado: $MANUAL_SHUTDOWN_MARKER" >> "$SERVER_DIR/logs/recovery.log" 2>/dev/null || true

# 1. Salvar o mundo e parar o Minecraft corretamente
SERVER_PID=""
if [ -f "$SERVER_PID_FILE" ]; then
    SERVER_PID=$(cat "$SERVER_PID_FILE")
fi

# Se não tem PID file, tenta encontrar por nome
if [ -z "$SERVER_PID" ] || ! is_running "$SERVER_PID"; then
    FOUND_PID=$(pgrep -f "fabric-server-launch.jar" 2>/dev/null | head -1)
    if [ -n "$FOUND_PID" ]; then
        SERVER_PID="$FOUND_PID"
    fi
fi

if [ -n "$SERVER_PID" ] && is_running "$SERVER_PID"; then
    echo "💾 Salvando o mundo do Minecraft..."
    mc_command "save-all"
    sleep 3

    echo "🛑 Encerrando o servidor Minecraft (PID: $SERVER_PID)..."
    mc_command "stop"
    sleep 2

    # Aguarda encerramento gracioso (até 120 segundos: pack pesado pode demorar salvando chunks)
    for i in $(seq 1 120); do
        if ! is_running "$SERVER_PID"; then
            echo "✅ Servidor Minecraft parado com sucesso."
            rm -f "$SERVER_PID_FILE"
            break
        fi
        sleep 1
    done

    if is_running "$SERVER_PID"; then
        echo "⚠️  Servidor não parou graciosamente. Forçando encerramento..."
        kill -9 "$SERVER_PID" 2>/dev/null
        rm -f "$SERVER_PID_FILE"
        echo "✅ Servidor Minecraft forçado a parar."
    fi
else
    echo "✅ Nenhum servidor Minecraft em execução."
    rm -f "$SERVER_PID_FILE"
fi

# Remove o FIFO
rm -f "$FIFO_FILE"

# 2. Encerrar o Playit.gg daemon
PLAYITD_PID=""
if [ -f "$PLAYITD_PID_FILE" ]; then
    PLAYITD_PID=$(cat "$PLAYITD_PID_FILE")
fi

if [ -z "$PLAYITD_PID" ] || ! is_running "$PLAYITD_PID"; then
    FOUND_PID=$(pgrep -f "playit/playitd" 2>/dev/null | head -1)
    if [ -n "$FOUND_PID" ]; then
        PLAYITD_PID="$FOUND_PID"
    fi
fi

if [ -n "$PLAYITD_PID" ] && is_running "$PLAYITD_PID"; then
    echo "🛑 Encerrando o Playit.gg daemon (PID: $PLAYITD_PID)..."
    kill "$PLAYITD_PID" 2>/dev/null
    sleep 2
    if is_running "$PLAYITD_PID"; then
        kill -9 "$PLAYITD_PID" 2>/dev/null
    fi
    echo "✅ Playit.gg daemon parado."
    rm -f "$PLAYITD_PID_FILE"
else
    echo "✅ Nenhum Playit.gg daemon em execução."
    rm -f "$PLAYITD_PID_FILE"
fi

# 3. Encerrar o processo de backups automáticos
WATCHER_PID=""
if [ -f "$WATCHER_PID_FILE" ]; then
    WATCHER_PID=$(cat "$WATCHER_PID_FILE")
fi

if [ -z "$WATCHER_PID" ] || ! is_running "$WATCHER_PID"; then
    FOUND_PID=$(pgrep -f "backup-watcher.sh" 2>/dev/null | head -1)
    if [ -n "$FOUND_PID" ]; then
        WATCHER_PID="$FOUND_PID"
    fi
fi

if [ -n "$WATCHER_PID" ] && is_running "$WATCHER_PID"; then
    echo "🛑 Encerrando o backup automático (PID: $WATCHER_PID)..."
    kill "$WATCHER_PID" 2>/dev/null
    sleep 1
    if is_running "$WATCHER_PID"; then
        kill -9 "$WATCHER_PID" 2>/dev/null
    fi
    echo "✅ Backup automático parado."
    rm -f "$WATCHER_PID_FILE"
else
    echo "✅ Nenhum backup automático em execução."
    rm -f "$WATCHER_PID_FILE"
fi

# 4. Encerrar o watcher de recuperação automática (por último, para ele não
#    religar os serviços acima durante o desligamento). Sem isto, o recovery
#    continuava vivo após o stop.sh e podia reiniciar tudo.
RECOVERY_PID=""
if [ -f "$RECOVERY_PID_FILE" ]; then
    RECOVERY_PID=$(cat "$RECOVERY_PID_FILE")
fi

if [ -z "$RECOVERY_PID" ] || ! is_running "$RECOVERY_PID"; then
    FOUND_PID=$(pgrep -f "recovery.sh" 2>/dev/null | head -1)
    if [ -n "$FOUND_PID" ]; then
        RECOVERY_PID="$FOUND_PID"
    fi
fi

if [ -n "$RECOVERY_PID" ] && is_running "$RECOVERY_PID"; then
    echo "🛑 Encerrando o watcher de recuperação (PID: $RECOVERY_PID)..."
    kill "$RECOVERY_PID" 2>/dev/null
    sleep 2
    if is_running "$RECOVERY_PID"; then
        kill -9 "$RECOVERY_PID" 2>/dev/null
    fi
    echo "✅ Watcher de recuperação parado."
    rm -f "$RECOVERY_PID_FILE"
else
    echo "✅ Nenhum watcher de recuperação em execução."
    rm -f "$RECOVERY_PID_FILE"
fi

echo ""
echo "✅ Todos os serviços foram encerrados."
echo "   Marcador de desligamento manual criado: $MANUAL_SHUTDOWN_MARKER"
echo "   O watcher de recuperação não reiniciará os serviços automaticamente."
