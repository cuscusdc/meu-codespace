#!/bin/bash
# recovery.sh - Watchdog de recuperação automática de crashes
# Servidor: CUSCUSDC Survival (Fabric 1.20.1)
#
# Detecta crashes do Minecraft e Playit.gg e tenta reiniciá-los.
# Diferencia crashes de desligamentos manuais (via stop.sh).
# Limita tentativas de reinicialização para evitar loops de crash.

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

# Arquivos de PID e caminhos
SERVER_PID_FILE="$SERVER_DIR/server.pid"
PLAYITD_PID_FILE="$SERVER_DIR/playit/playitd.pid"
WATCHER_PID_FILE="$SERVER_DIR/backup-watcher.pid"
RECOVERY_PID_FILE="$SERVER_DIR/recovery.pid"
RECOVERY_LOG_FILE="$SERVER_DIR/logs/recovery.log"
MANUAL_SHUTDOWN_MARKER="$SERVER_DIR/.manual_shutdown"
CRASH_COUNT_FILE="$SERVER_DIR/.crash_count"
LOG_FILE="$SERVER_DIR/logs/server.log"
PLAYIT_LOG_FILE="$SERVER_DIR/logs/playit.log"
FIFO_FILE="$SERVER_DIR/server.fifo"
JAVA_CMD="${JAVA_HOME:-/usr/local/sdkman/candidates/java/current}/bin/java"
PLAYITD_BIN="$SERVER_DIR/playit/playitd"
PLAYIT_SOCKET="$SERVER_DIR/playit/playit.sock"
PLAYIT_SECRET="$SERVER_DIR/playit/playit.toml"

# Configuração de limites de reinicialização
MAX_CRASH_RESTARTS=5          # Máximo de reinicializações por janela de tempo
CRASH_WINDOW_SECONDS=600      # Janela de 10 minutos para contar crashes
RESTART_DELAY_SECONDS=15      # Espera antes de tentar reiniciar após crash

# Detecta Java disponível
if [ -z "$JAVA_HOME" ] || [ ! -x "$JAVA_CMD" ]; then
    JAVA_CMD="java"
fi

# Função para verificar se um PID está ativo
is_running() {
    local pid="$1"
    [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null
}

# Função para log do recovery
recovery_log() {
    local msg="$1"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [RECOVERY] $msg" | tee -a "$RECOVERY_LOG_FILE"
}

# Função para verificar se há marcador de desligamento manual
is_manual_shutdown() {
    [ -f "$MANUAL_SHUTDOWN_MARKER" ]
}

# Função para limpar marcador de desligamento manual
clear_manual_shutdown() {
    rm -f "$MANUAL_SHUTDOWN_MARKER"
}

# Função para registrar um crash
register_crash() {
    local service="$1"
    local now=$(date +%s)
    local count_file="$CRASH_COUNT_FILE"

    # Lê o arquivo de contagem de crashes
    local crash_data=""
    if [ -f "$count_file" ]; then
        crash_data=$(cat "$count_file")
    fi

    # Filtra entradas antigas (fora da janela de tempo)
    local filtered=""
    local count=0
    if [ -n "$crash_data" ]; then
        while IFS='|' read -r timestamp svc; do
            [ -z "$timestamp" ] && continue
            if [ $((now - timestamp)) -lt "$CRASH_WINDOW_SECONDS" ]; then
                filtered="${filtered}${timestamp}|${svc}"$'\n'
                if [ "$svc" = "$service" ]; then
                    count=$((count + 1))
                fi
            fi
        done <<< "$crash_data"
    fi

    # Registra o novo crash
    filtered="${filtered}${now}|${service}"$'\n'
    count=$((count + 1))

    echo "$filtered" > "$count_file"
    echo "$count"
}

# Função para verificar se excedeu o limite de crashes
exceeds_crash_limit() {
    local service="$1"
    local now=$(date +%s)
    local count_file="$CRASH_COUNT_FILE"

    if [ ! -f "$count_file" ]; then
        return 1
    fi

    local count=0
    while IFS='|' read -r timestamp svc; do
        [ -z "$timestamp" ] && continue
        if [ $((now - timestamp)) -lt "$CRASH_WINDOW_SECONDS" ] && [ "$svc" = "$service" ]; then
            count=$((count + 1))
        fi
    done < "$count_file"

    [ "$count" -ge "$MAX_CRASH_RESTARTS" ]
}

# Função para iniciar o Minecraft
start_minecraft() {
    # Verifica duplicados
    if [ -f "$SERVER_PID_FILE" ]; then
        local old_pid=$(cat "$SERVER_PID_FILE")
        if is_running "$old_pid"; then
            recovery_log "Minecraft já está em execução (PID: $old_pid). Pulando reinicialização."
            return 0
        else
            rm -f "$SERVER_PID_FILE"
        fi
    fi

    # Verifica limite de crashes
    if exceeds_crash_limit "minecraft"; then
        recovery_log "LIMITE DE CRASHES EXCEDIDO para Minecraft. Não tentará reiniciar."
        recovery_log "Aguardando intervenção manual. Use ./start.sh após resolver o problema."
        return 1
    fi

    # Verifica EULA
    if ! grep -q "^eula=true" eula.txt 2>/dev/null; then
        recovery_log "EULA não aceita. Não é possível iniciar o Minecraft."
        return 1
    fi

    # Detecta memória
    local total_ram_mb=$(free -m | awk '/^Mem:/ {print $2}')
    local max_heap init_heap
    if [ "$total_ram_mb" -gt 14000 ]; then
        max_heap="4G"; init_heap="2G"
    elif [ "$total_ram_mb" -gt 7000 ]; then
        max_heap="3G"; init_heap="1536M"
    else
        max_heap="2G"; init_heap="1G"
    fi

    recovery_log "Iniciando Minecraft (memória: $init_heap / $max_heap)..."

    # Offset do log antes do reboot: o "Done" só vale se for desta inicialização
    local log_offset=0
    [ -f "$LOG_FILE" ] && log_offset=$(stat -c%s "$LOG_FILE" 2>/dev/null || echo 0)

    # Cria FIFO se não existir
    [ -p "$FIFO_FILE" ] || mkfifo "$FIFO_FILE"

    # Inicia o Minecraft
    # AuthCore removido intencionalmente: servidor usa login online (Mojang).
    if [ -f "$SERVER_DIR/mods/authcore.jar" ]; then
        echo "⚠️  Removendo mods/authcore.jar (mod de autenticacao removido intencionalmente; nao reinstalar)"
        rm -f "$SERVER_DIR/mods/authcore.jar"
        rm -rf "$SERVER_DIR/config/authcore"
    fi
    setsid "$JAVA_CMD" \
        -Xms"$init_heap" \
        -Xmx"$max_heap" \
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

    local mc_pid=$!
    echo "$mc_pid" > "$SERVER_PID_FILE"

    # Mantém o FIFO aberto (RDWR) enquanto o Java viver; sem isso o primeiro
    # escritor que fecha gera EOF no stdin e comandos como stop são perdidos.
    if ! pgrep -f "$FIFO_FILE" >/dev/null 2>&1; then
        setsid bash -c 'exec 3<>"$1"; while kill -0 "$2" 2>/dev/null; do sleep 5; done' _ "$FIFO_FILE" "$mc_pid" >/dev/null 2>&1 &
    fi

    # Aguarda o servidor ficar disponível
    local ready=false
    for i in $(seq 1 30); do
        if ! is_running "$mc_pid"; then
            recovery_log "Minecraft encerrou inesperadamente durante a inicialização."
            rm -f "$SERVER_PID_FILE" "$FIFO_FILE"
            register_crash "minecraft"
            return 1
        fi
        if tail -c "+$((log_offset + 1))" "$LOG_FILE" 2>/dev/null | grep -aq 'Done ('; then
            ready=true
            break
        fi
        sleep 2
    done

    if [ "$ready" = true ]; then
        recovery_log "Minecraft iniciado com PID: $mc_pid"
        # Limpa contagem de crashes após inicialização bem-sucedida
        : > "$CRASH_COUNT_FILE"
        return 0
    else
        recovery_log "Minecraft iniciado (PID: $mc_pid) mas ainda carregando."
        return 0
    fi
}

# Função para iniciar o Playit.gg
start_playit() {
    # Verifica duplicados
    if [ -f "$PLAYITD_PID_FILE" ]; then
        local old_pid=$(cat "$PLAYITD_PID_FILE")
        if is_running "$old_pid"; then
            recovery_log "Playit.gg já está em execução (PID: $old_pid). Pulando reinicialização."
            return 0
        else
            rm -f "$PLAYITD_PID_FILE"
        fi
    fi

    # Verifica limite de crashes
    if exceeds_crash_limit "playit"; then
        recovery_log "LIMITE DE CRASHES EXCEDIDO para Playit.gg. Não tentará reiniciar."
        return 1
    fi

    if [ ! -f "$PLAYITD_BIN" ] || [ ! -x "$PLAYITD_BIN" ]; then
        recovery_log "Daemon Playit.gg não encontrado em: $PLAYITD_BIN"
        return 1
    fi

    recovery_log "Iniciando Playit.gg daemon..."

    local playit_log_offset=0
    [ -f "$PLAYIT_LOG_FILE" ] && playit_log_offset=$(stat -c%s "$PLAYIT_LOG_FILE" 2>/dev/null || echo 0)

    # Remove socket antigo
    rm -f "$PLAYIT_SOCKET"

    setsid "$PLAYITD_BIN" \
        --socket-path="$PLAYIT_SOCKET" \
        --secret-path="$PLAYIT_SECRET" \
        >> "$PLAYIT_LOG_FILE" 2>&1 &

    local playit_pid=$!
    echo "$playit_pid" > "$PLAYITD_PID_FILE"

    # Aguarda o túnel ficar disponível: processo vivo, socket IPC presente e
    # "playit connected" registrado no log DESTA inicialização
    local tunnel_ready=false
    for i in $(seq 1 15); do
        if ! is_running "$playit_pid"; then
            recovery_log "Playit.gg encerrou inesperadamente durante a inicialização."
            rm -f "$PLAYITD_PID_FILE"
            register_crash "playit"
            return 1
        fi
        if [ -S "$PLAYIT_SOCKET" ] && tail -c "+$((playit_log_offset + 1))" "$PLAYIT_LOG_FILE" 2>/dev/null | grep -aq 'playit connected'; then
            tunnel_ready=true
            break
        fi
        sleep 2
    done

    if [ "$tunnel_ready" = true ]; then
        recovery_log "Playit.gg iniciado e conectado com PID: $playit_pid"
        : > "$CRASH_COUNT_FILE"
        return 0
    elif is_running "$playit_pid"; then
        recovery_log "Playit.gg iniciado (PID: $playit_pid) mas conexão ainda não confirmada no log."
        return 0
    else
        recovery_log "Playit.gg falhou ao iniciar."
        register_crash "playit"
        return 1
    fi
}

# Função para iniciar o backup-watcher
start_watcher() {
    if [ -f "$WATCHER_PID_FILE" ]; then
        local old_pid=$(cat "$WATCHER_PID_FILE")
        if is_running "$old_pid"; then
            recovery_log "Backup-watcher já está em execução (PID: $old_pid). Pulando."
            return 0
        else
            rm -f "$WATCHER_PID_FILE"
        fi
    fi

    if [ ! -f "$SERVER_DIR/backup-watcher.sh" ] || [ ! -x "$SERVER_DIR/backup-watcher.sh" ]; then
        recovery_log "backup-watcher.sh não encontrado ou não executável."
        return 1
    fi

    recovery_log "Iniciando backup-watcher..."
    setsid "$SERVER_DIR/backup-watcher.sh" >> "$SERVER_DIR/logs/backup_watcher.log" 2>&1 &
    local watcher_pid=$!
    echo "$watcher_pid" > "$WATCHER_PID_FILE"
    recovery_log "Backup-watcher iniciado com PID: $watcher_pid"
    return 0
}

# Não permite dois watchdogs ao mesmo tempo
if [ -f "$RECOVERY_PID_FILE" ]; then
    existing_pid=$(cat "$RECOVERY_PID_FILE" 2>/dev/null)
    if [ -n "$existing_pid" ] && [ "$existing_pid" != "$$" ] && is_running "$existing_pid"; then
        recovery_log "Outro watcher de recuperação já está em execução (PID: $existing_pid). Encerrando."
        exit 1
    fi
fi

# Salva o PID do recovery
echo "$$" > "$RECOVERY_PID_FILE"

# Limpa o PID file ao sair
cleanup() {
    rm -f "$RECOVERY_PID_FILE"
    exit 0
}
trap cleanup SIGTERM SIGINT

recovery_log "Watchdog de recuperação iniciado (PID: $$)"
recovery_log "Limite de crashes: $MAX_CRASH_RESTARTS por janela de $((CRASH_WINDOW_SECONDS / 60)) minutos"

# Loop principal do recovery
# NOTA: variáveis do loop principal NÃO usam "local" (só é válido dentro de
# função; fora dela o bash falha e as verificações de crash nunca executavam).
manual_shutdown_logged=false
while true; do
    # Desligamento manual: NÃO remove o marcador. Quem o remove é o start.sh,
    # quando o usuário pede explicitamente para iniciar. Remover aqui faria o
    # watchdog religar tudo ~30s após um stop.sh intencional.
    if is_manual_shutdown; then
        if [ "$manual_shutdown_logged" = false ]; then
            recovery_log "Desligamento manual detectado. Não reiniciando serviços (marcador mantido até o próximo ./start.sh)."
            manual_shutdown_logged=true
        fi
        sleep 30
        continue
    fi
    manual_shutdown_logged=false

    # Verifica Minecraft
    mc_running=false
    mc_pid=""
    if [ -f "$SERVER_PID_FILE" ]; then
        mc_pid=$(cat "$SERVER_PID_FILE")
        if is_running "$mc_pid"; then
            mc_running=true
        fi
    fi
    if [ "$mc_running" = false ]; then
        found_pid=$(pgrep -f "fabric-server-launch.jar" 2>/dev/null | head -1)
        if [ -n "$found_pid" ]; then
            mc_running=true
            echo "$found_pid" > "$SERVER_PID_FILE"
        fi
    fi

    if [ "$mc_running" = false ]; then
        recovery_log "CRASH DETECTADO: Minecraft não está em execução."
        sleep "$RESTART_DELAY_SECONDS"
        # stop.sh pode ter sido executado durante a espera
        is_manual_shutdown || start_minecraft
    fi

    # Verifica Playit.gg
    playit_running=false
    playit_pid=""
    if [ -f "$PLAYITD_PID_FILE" ]; then
        playit_pid=$(cat "$PLAYITD_PID_FILE")
        if is_running "$playit_pid"; then
            playit_running=true
        fi
    fi
    if [ "$playit_running" = false ]; then
        found_pid=$(pgrep -f "playit/playitd" 2>/dev/null | head -1)
        if [ -n "$found_pid" ]; then
            playit_running=true
            echo "$found_pid" > "$PLAYITD_PID_FILE"
        fi
    fi

    if [ "$playit_running" = false ]; then
        recovery_log "CRASH DETECTADO: Playit.gg não está em execução."
        sleep "$RESTART_DELAY_SECONDS"
        is_manual_shutdown || start_playit
    fi

    # Verifica backup-watcher
    watcher_running=false
    watcher_pid=""
    if [ -f "$WATCHER_PID_FILE" ]; then
        watcher_pid=$(cat "$WATCHER_PID_FILE")
        if is_running "$watcher_pid"; then
            watcher_running=true
        fi
    fi
    if [ "$watcher_running" = false ]; then
        found_pid=$(pgrep -f "backup-watcher.sh" 2>/dev/null | head -1)
        if [ -n "$found_pid" ]; then
            watcher_running=true
            echo "$found_pid" > "$WATCHER_PID_FILE"
        fi
    fi

    if [ "$watcher_running" = false ]; then
        recovery_log "CRASH DETECTADO: backup-watcher não está em execução."
        sleep "$RESTART_DELAY_SECONDS"
        is_manual_shutdown || start_watcher
    fi

    # Aguarda antes da próxima verificação (30 segundos)
    sleep 30
done
