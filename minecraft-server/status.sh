#!/bin/bash
# status.sh - Verifica o status de todos os serviços do CUSCUSDC Survival
# ONLINE/CONECTADO só são exibidos após validação real (Done no log, porta
# escutando, ping de status do Minecraft e túnel consultado via socket IPC).

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1
source "$SERVER_DIR/common.sh"

BACKUP_DIR="$SERVER_DIR/backups"

get_process_info() {
    local pid="$1"
    if is_running "$pid"; then
        local info
        info=$(ps -p "$pid" -o %cpu,%mem,etime,comm 2>/dev/null | tail -1)
        if [ -n "$info" ]; then
            echo "$info" | while read cpu mem etime comm; do
                echo "   CPU: ${cpu}%  RAM: ${mem}%  Tempo: ${etime}"
            done
        fi
    fi
}

SERVER_PID=$(find_mc_pid)
MC_DONE=false; MC_PORT_OK=false; MC_SLP_OK=false; MC_ONLINE=false
if [ -n "$SERVER_PID" ] && is_running "$SERVER_PID"; then
    mc_is_done_current && MC_DONE=true
    port_listening "$MC_PORT" && MC_PORT_OK=true
    if [ "$MC_DONE" = true ] && [ "$MC_PORT_OK" = true ]; then
        mc_responding && MC_SLP_OK=true
    fi
    [ "$MC_DONE" = true ] && [ "$MC_PORT_OK" = true ] && [ "$MC_SLP_OK" = true ] && MC_ONLINE=true
fi

PLAYITD_PID=$(find_playitd_pid)
PLAYIT_RUNNING=false; PUBLIC_ADDR=""; FORWARDING_OK=false; PLAYIT_CONNECTED=false
if playit_daemon_running; then
    PLAYIT_RUNNING=true
    PUBLIC_ADDR=$(get_public_address 2)
    if [ -n "$PUBLIC_ADDR" ] && [ "$MC_ONLINE" = true ]; then
        for try in 1 2 3; do
            if tunnel_forwarding_ok "$PUBLIC_ADDR"; then
                FORWARDING_OK=true
                break
            fi
            sleep 2
        done
    fi
    if [ -n "$PUBLIC_ADDR" ] && [ "$FORWARDING_OK" = true ]; then
        PLAYIT_CONNECTED=true
    fi
fi

WATCHER_PID=$(find_watcher_pid)
RECOVERY_PID=$(find_recovery_pid)

echo "================================================"
echo "          CUSCUSDC SURVIVAL"
echo "================================================"
if [ "$MC_ONLINE" = true ]; then
    echo "Minecraft: ONLINE"
elif [ -n "$SERVER_PID" ] && is_running "$SERVER_PID"; then
    echo "Minecraft: CARREGANDO"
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
echo "================================================"
echo ""

echo "🎮 Servidor Minecraft (Fabric 1.20.1):"
if [ -n "$SERVER_PID" ] && is_running "$SERVER_PID"; then
    echo "   ✅ Processo em execução (PID: $SERVER_PID)"
    get_process_info "$SERVER_PID"
    if [ "$MC_DONE" = true ]; then
        echo "   ✅ Log: mensagem Done após o início atual"
    else
        echo "   ❌ Log: Done ainda não encontrado para o início atual"
    fi
    if [ "$MC_PORT_OK" = true ]; then
        echo "   ✅ Porta TCP $MC_PORT escutando"
    else
        echo "   ❌ Porta TCP $MC_PORT não está escutando"
    fi
    if [ "$MC_SLP_OK" = true ]; then
        echo "   ✅ Ping de status (Server List Ping) respondeu"
    else
        echo "   ❌ Ping de status não respondeu"
    fi
    if [ -f "$LOG_FILE" ]; then
        echo "   Último log: $(tail -1 "$LOG_FILE" 2>/dev/null)"
    fi
else
    echo "   ❌ Não está em execução."
fi

echo ""
echo "🌐 Playit.gg (túnel público):"
if [ "$PLAYIT_RUNNING" = true ]; then
    echo "   ✅ playitd em execução (PID: ${PLAYITD_PID:-desconhecido}, socket IPC: running)"
    [ -n "$PLAYITD_PID" ] && get_process_info "$PLAYITD_PID"
    if [ -n "$PUBLIC_ADDR" ]; then
        echo "   📎 Endereço público: $PUBLIC_ADDR"
    else
        echo "   📎 Endereço público: não obtido via playit attach (verifique logs/playit.log)"
    fi
    if [ "$FORWARDING_OK" = true ]; then
        echo "   ✅ Encaminhamento confirmado (ping de status pelo endereço público respondeu)"
    elif [ -n "$PUBLIC_ADDR" ]; then
        echo "   ❌ Encaminhamento não confirmado pelo endereço público"
    fi
    if playit_ipv6_unreachable_but_ipv4; then
        echo "   ℹ️  IPv6 sem rota global (Network unreachable); túnel conectado via IPv4 por fallback automático do playitd"
    fi
else
    echo "   ❌ Não está em execução ou socket IPC indisponível."
    if [ -S "$PLAYIT_SOCKET" ]; then
        echo "   Socket existe, mas 'playit status' não retornou Phase: running."
    fi
fi

echo ""
echo "🕐 Backup automático (a cada hora):"
if [ -n "$WATCHER_PID" ] && is_running "$WATCHER_PID"; then
    echo "   ✅ Em execução (PID: $WATCHER_PID)"
    get_process_info "$WATCHER_PID"
else
    echo "   ❌ Não está em execução."
fi

echo ""
echo "📦 Backups disponíveis:"
if [ -d "$BACKUP_DIR" ]; then
    BACKUP_COUNT=$(ls -1 "$BACKUP_DIR"/backup_*.tar.gz 2>/dev/null | wc -l)
    if [ "$BACKUP_COUNT" -gt 0 ]; then
        echo "   Total: $BACKUP_COUNT backup(s)"
        ls -t "$BACKUP_DIR"/backup_*.tar.gz 2>/dev/null | head -5 | while read b; do
            SIZE=$(du -h "$b" 2>/dev/null | cut -f1)
            DATE=$(basename "$b" | sed 's/backup_//;s/.tar.gz//')
            echo "   $(basename "$b") ($SIZE) - $DATE"
        done
    else
        echo "   Nenhum backup encontrado."
    fi
else
    echo "   Diretório de backups não existe."
fi

echo ""
echo "👁️  Watcher de recuperação automática:"
if [ -n "$RECOVERY_PID" ] && is_running "$RECOVERY_PID"; then
    echo "   ✅ Em execução (PID: $RECOVERY_PID)"
    get_process_info "$RECOVERY_PID"
else
    echo "   ❌ Não está em execução."
fi

if [ -f "$MANUAL_SHUTDOWN_MARKER" ]; then
    echo ""
    echo "⚠️  Desligamento manual ativo: os serviços não serão reiniciados automaticamente."
    echo "   Execute ./start.sh para iniciar novamente e limpar o marcador."
fi

echo ""
echo "📊 Contagem de crashes (últimos 10 min):"
CRASH_COUNT_FILE="$SERVER_DIR/.crash_count"
if [ -f "$CRASH_COUNT_FILE" ]; then
    now=$(date +%s)
    mc_count=0
    playit_count=0
    while IFS='|' read -r timestamp svc; do
        [ -z "$timestamp" ] && continue
        case "$timestamp" in *[!0-9]*) continue;; esac
        if [ $((now - timestamp)) -lt 600 ]; then
            if [ "$svc" = "minecraft" ]; then
                mc_count=$((mc_count + 1))
            elif [ "$svc" = "playit" ]; then
                playit_count=$((playit_count + 1))
            fi
        fi
    done < "$CRASH_COUNT_FILE"
    echo "   Minecraft: $mc_count crash(es)"
    echo "   Playit.gg: $playit_count crash(es)"
else
    echo "   Sem crashes registrados."
fi

echo ""
echo "================================================"

if [ "$MC_ONLINE" = true ] && [ "$PLAYIT_CONNECTED" = true ]; then
    exit 0
fi
exit 1
