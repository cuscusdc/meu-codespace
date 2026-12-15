#!/bin/bash
# backup-watcher.sh - Executa backups automáticos a cada hora
# Gerenciado por PID via backup-watcher.pid

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

WATCHER_PID_FILE="$SERVER_DIR/backup-watcher.pid"
LOG_FILE="$SERVER_DIR/logs/backup_watcher.log"

# Salva o próprio PID para gerenciamento
echo "$$" > "$WATCHER_PID_FILE"

# Limpa o PID file ao sair
cleanup() {
    rm -f "$WATCHER_PID_FILE"
    exit 0
}
trap cleanup SIGTERM SIGINT

echo "🕐 Watcher de backup automático iniciado (PID: $$)"
echo "   Intervalo: 1 hora"
echo "   Logs: $LOG_FILE"

while true; do
    TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")
    echo "[$TIMESTAMP] Executando backup automático..." >> "$LOG_FILE"
    "$SERVER_DIR/backup.sh" >> "$LOG_FILE" 2>&1
    echo "[$TIMESTAMP] Backup concluído. Próximo em 1 hora." >> "$LOG_FILE"
    sleep 3600  # Aguarda 1 hora
done
