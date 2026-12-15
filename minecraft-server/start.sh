#!/bin/bash
# start.sh - Inicia o servidor Minecraft Fabric, Playit.gg e backups automáticos
# Servidor: CUSCUSDC Survival (Fabric 1.20.1)

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1
source "$SERVER_DIR/common.sh"

JAVA_CMD="${JAVA_HOME:-/usr/local/sdkman/candidates/java/current}/bin/java"
if [ -z "$JAVA_HOME" ] || [ ! -x "$JAVA_CMD" ]; then
    JAVA_CMD="java"
fi

# Inicialização intencional via start.sh: limpa o marcador de desligamento
# manual logo no início, inclusive nos caminhos de "já está em execução".
rm -f "$MANUAL_SHUTDOWN_MARKER"

if ! grep -q "^eula=true" eula.txt 2>/dev/null; then
    echo "❌ EULA não aceita. Edite eula.txt e defina eula=true"
    exit 1
fi

mkdir -p "$SERVER_DIR/logs"

TOTAL_RAM_MB=$(free -m | awk '/^Mem:/ {print $2}')
if [ "$TOTAL_RAM_MB" -gt 14000 ]; then
    MAX_HEAP="4G"; INIT_HEAP="2G"
elif [ "$TOTAL_RAM_MB" -gt 7000 ]; then
    MAX_HEAP="3G"; INIT_HEAP="1536M"
else
    MAX_HEAP="2G"; INIT_HEAP="1G"
fi

echo "🚀 Iniciando CUSCUSDC Survival..."
echo "   Diretório: $SERVER_DIR"
echo "   Java: $($JAVA_CMD -version 2>&1 | head -1)"
echo "   Memória: $INIT_HEAP / $MAX_HEAP"
echo "   Logs: $LOG_FILE"

SERVER_PID=$(find_mc_pid)
MC_READY=false
MC_DONE=false
MC_REUSED=false
if [ -n "$SERVER_PID" ] && is_running "$SERVER_PID"; then
    MC_REUSED=true
    echo "⚠️  Minecraft já está em execução (PID: $SERVER_PID). Reutilizando."
    echo "$SERVER_PID" > "$SERVER_PID_FILE"
    start_fifo_holder "$SERVER_PID"
else
    rm -f "$SERVER_PID_FILE"
    MC_LOG_OFFSET=$(file_offset "$LOG_FILE")

    rm -f "$FIFO_FILE"
    mkfifo "$FIFO_FILE"

    # AuthCore removido intencionalmente: servidor usa login online (Mojang).
    if [ -f "$SERVER_DIR/mods/authcore.jar" ]; then
        echo "⚠️  Removendo mods/authcore.jar (mod de autenticacao removido intencionalmente; nao reinstalar)"
        rm -f "$SERVER_DIR/mods/authcore.jar"
        rm -rf "$SERVER_DIR/config/authcore"
    fi
    setsid "$JAVA_CMD" \
        -Xms"$INIT_HEAP" \
        -Xmx"$MAX_HEAP" \
        -XX:+UseG1GC \
        -XX:+ParallelRefProcEnabled \
        -XX:MaxGCPauseMillis=200 \
        -XX:+UnlockExperimentalVMOptions \
        -XX:+DisableExplicitGC \
        -XX:+AlwaysTenure \
        -XX:TargetSurvivorRatio=90 \
        -XX:MaxTenuringThreshold=15 \
        -XX:G1MixedGCCountTarget=8 \
        -XX:G1MixedGCLiveThresholdPercent=90 \
        -XX:G1RSetUpdatingPauseTimePercent=5 \
        -XX:SurvivorRatio=32 \
        -XX:+PerfDisableSharedMem \
        -XX:MaxMetaspaceSize=2G \
        -XX:+UseStringDeduplication \
        -jar fabric-server-launch.jar nogui \
        < "$FIFO_FILE" \
        >> "$LOG_FILE" 2>&1 &

    LAUNCH_PID=$!
    sleep 1
    SERVER_PID=$(find_mc_pid)
    [ -n "$SERVER_PID" ] || SERVER_PID="$LAUNCH_PID"
    echo "$SERVER_PID" > "$SERVER_PID_FILE"
    start_fifo_holder "$SERVER_PID"

    echo ""
    echo "⏳ Aguardando o Minecraft terminar de carregar (mensagem Done no log)..."
    for i in $(seq 1 90); do
        if ! is_running "$SERVER_PID"; then
            echo "❌ Falha: o servidor Minecraft encerrou inesperadamente. Verifique: $LOG_FILE"
            rm -f "$SERVER_PID_FILE" "$FIFO_FILE"
            exit 1
        fi
        if mc_done_since "$MC_LOG_OFFSET"; then
            MC_DONE=true
            break
        fi
        sleep 2
    done
fi

# Somente no caminho "já estava em execução" vale procurar o Done no log
# inteiro (após o último "Starting Minecraft server on"). Numa inicialização
# nova isso aceitaria o Done do boot anterior antes do novo Done aparecer.
if [ "$MC_REUSED" = true ] && [ "$MC_DONE" = false ]; then
    echo ""
    echo "⏳ Aguardando o Minecraft terminar de carregar (mensagem Done no log)..."
    for i in $(seq 1 90); do
        if ! is_running "$SERVER_PID"; then
            echo "❌ Falha: o servidor Minecraft encerrou inesperadamente. Verifique: $LOG_FILE"
            exit 1
        fi
        if mc_is_done_current; then
            MC_DONE=true
            break
        fi
        sleep 2
    done
fi

if [ "$MC_DONE" = true ]; then
    echo "⏳ Aguardando a porta TCP $MC_PORT escutar..."
    for i in $(seq 1 15); do
        port_listening "$MC_PORT" && break
        sleep 2
    done
fi

if [ "$MC_DONE" = true ] && port_listening "$MC_PORT"; then
    if mc_responding; then
        MC_READY=true
    else
        for i in 1 2 3; do
            sleep 2
            mc_responding && { MC_READY=true; break; }
        done
    fi
    if [ "$MC_READY" = true ]; then
        echo "✅ Minecraft pronto (PID: $SERVER_PID, Done no log, porta $MC_PORT escutando e respondendo ao ping de status)"
    else
        echo "⚠️  Minecraft carregou (Done/porta), mas não respondeu ao ping de status local."
    fi
else
    echo "⚠️  Minecraft ainda não está completamente pronto (PID: ${SERVER_PID:-nenhum}). Verifique: $LOG_FILE"
fi

PLAYITD_PID=$(find_playitd_pid)
PLAYIT_CONNECTED=false
FORWARDING_OK=false
PUBLIC_ADDR=""
if playit_daemon_running; then
    echo "⚠️  Playit.gg (playitd) já está em execução (PID: ${PLAYITD_PID:-desconhecido}). Reutilizando."
else
    if [ -f "$PLAYITD_BIN" ] && [ -x "$PLAYITD_BIN" ]; then
        echo ""
        echo "🌐 Iniciando daemon Playit.gg (playitd) para o túnel público..."
        PLAYIT_LOG_OFFSET=$(file_offset "$PLAYIT_LOG_FILE")
        rm -f "$PLAYIT_SOCKET"

        setsid "$PLAYITD_BIN" \
            --socket-path="$PLAYIT_SOCKET" \
            --secret-path="$PLAYIT_SECRET" \
            >> "$PLAYIT_LOG_FILE" 2>&1 &

        LAUNCH_PID=$!
        echo "⏳ Aguardando o playitd conectar (socket IPC + log 'playit connected')..."
        for i in $(seq 1 30); do
            if playit_daemon_running; then
                break
            fi
            FOUND_PID=$(find_playitd_pid)
            if [ -n "$FOUND_PID" ]; then
                PLAYITD_PID="$FOUND_PID"
            elif ! is_running "$LAUNCH_PID" && ! is_running "${PLAYITD_PID:-}"; then
                sleep 1
                FOUND_PID=$(find_playitd_pid)
                [ -n "$FOUND_PID" ] || break
            fi
            sleep 2
        done
        PLAYITD_PID=$(find_playitd_pid)
        [ -n "$PLAYITD_PID" ] || PLAYITD_PID="$LAUNCH_PID"
        echo "$PLAYITD_PID" > "$PLAYITD_PID_FILE"
    else
        echo ""
        echo "⚠️  Daemon Playit.gg não encontrado em: $PLAYITD_BIN"
    fi
fi

if playit_daemon_running; then
    [ -n "$PLAYITD_PID" ] || PLAYITD_PID=$(find_playitd_pid)
    [ -n "$PLAYITD_PID" ] && echo "$PLAYITD_PID" > "$PLAYITD_PID_FILE"

    if playit_ipv6_unreachable_but_ipv4; then
        echo "ℹ️  IPv6 sem rota global neste ambiente (Network unreachable); o playitd conectou via IPv4 (fallback automático)."
    fi

    echo "⏳ Consultando o túnel existente via playit attach (socket IPC)..."
    for i in 1 2 3; do
        PUBLIC_ADDR=$(get_public_address 1)
        [ -n "$PUBLIC_ADDR" ] && break
        sleep 2
    done

    if [ -n "$PUBLIC_ADDR" ] && [ "$MC_READY" = true ]; then
        echo "⏳ Verificando o encaminhamento do túnel até o Minecraft (ping de status no endereço público)..."
        # O registro do túnel na borda do Playit pode levar alguns segundos
        # após o "playit connected"; insiste por até ~1 minuto.
        for i in $(seq 1 12); do
            if tunnel_forwarding_ok "$PUBLIC_ADDR"; then
                FORWARDING_OK=true
                break
            fi
            sleep 3
        done
    fi

    if [ -n "$PUBLIC_ADDR" ] && [ "$MC_READY" = true ] && [ "$FORWARDING_OK" = true ]; then
        PLAYIT_CONNECTED=true
        echo "✅ Playit.gg conectado e encaminhando (PID: $PLAYITD_PID)"
        echo "   📎 Endereço público: $PUBLIC_ADDR"
    elif [ -n "$PUBLIC_ADDR" ]; then
        echo "⚠️  Playit.gg em execução e endereço público conhecido ($PUBLIC_ADDR), mas túnel ainda não confirmado."
    else
        echo "⚠️  Playit.gg em execução, mas o endereço público ainda não foi obtido. Verifique: $PLAYIT_LOG_FILE"
    fi
else
    echo "⚠️  Playit.gg não está conectado. Verifique: $PLAYIT_LOG_FILE"
fi

WATCHER_PID=$(find_watcher_pid)
if [ -n "$WATCHER_PID" ] && is_running "$WATCHER_PID"; then
    echo "⚠️  Backup automático já está em execução (PID: $WATCHER_PID). Reutilizando."
else
    rm -f "$WATCHER_PID_FILE"
    if [ -x "$SERVER_DIR/backup-watcher.sh" ]; then
        setsid "$SERVER_DIR/backup-watcher.sh" >> "$SERVER_DIR/logs/backup_watcher.log" 2>&1 &
        sleep 1
        WATCHER_PID=$(find_watcher_pid)
        [ -n "$WATCHER_PID" ] && echo "$WATCHER_PID" > "$WATCHER_PID_FILE"
        echo "✅ Backup automático iniciado (PID: ${WATCHER_PID:-desconhecido})"
    fi
fi

RECOVERY_PID=$(find_recovery_pid)
if [ -n "$RECOVERY_PID" ] && is_running "$RECOVERY_PID"; then
    echo "⚠️  Watcher de recuperação já está em execução (PID: $RECOVERY_PID). Reutilizando."
else
    rm -f "$RECOVERY_PID_FILE"
    if [ -x "$SERVER_DIR/recovery.sh" ]; then
        setsid "$SERVER_DIR/recovery.sh" >> "$SERVER_DIR/logs/recovery.log" 2>&1 &
        sleep 1
        RECOVERY_PID=$(find_recovery_pid)
        [ -n "$RECOVERY_PID" ] && echo "$RECOVERY_PID" > "$RECOVERY_PID_FILE"
        echo "✅ Watcher de recuperação iniciado (PID: ${RECOVERY_PID:-desconhecido})"
    fi
fi

echo ""
echo "================================================"
echo "          CUSCUSDC SURVIVAL"
echo "================================================"
if [ "$MC_READY" = true ]; then
    echo "Minecraft: ONLINE"
else
    echo "Minecraft: OFFLINE"
fi
echo "Versão: Fabric 1.20.1"
if [ "$PLAYIT_CONNECTED" = true ]; then
    echo "Playit.gg: CONECTADO"
else
    echo "Playit.gg: DESCONECTADO"
fi
if [ -n "$WATCHER_PID" ] && is_running "$WATCHER_PID"; then
    echo "Backups automáticos: ATIVOS"
else
    echo "Backups automáticos: INATIVOS"
fi
if [ -n "$RECOVERY_PID" ] && is_running "$RECOVERY_PID"; then
    echo "Recuperação automática: ATIVA"
else
    echo "Recuperação automática: INATIVA"
fi
echo ""
if [ -n "$PUBLIC_ADDR" ]; then
    echo "Endereço público: $PUBLIC_ADDR"
else
    echo "Endereço público: não disponível"
fi
echo ""
if [ "$MC_READY" = true ] && [ "$PLAYIT_CONNECTED" = true ]; then
    echo "Servidor pronto para receber jogadores!"
    echo "================================================"
    exit 0
fi
echo "Servidor ainda não está completamente disponível."
echo "================================================"
exit 1
