#!/bin/bash
# backup-watcher.sh - Executa backups automáticos a cada hora
# Execute em segundo plano com: nohup ./backup-watcher.sh &

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

LOG_FILE="$SERVER_DIR/logs/backup_watcher.log"

echo "🕐 Iniciando watcher de backup automático (a cada hora)..."
echo "   Logs: $LOG_FILE"

while true; do
    TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")
    echo "[$TIMESTAMP] Executando backup automático..." >> "$LOG_FILE"
    "$SERVER_DIR/backup.sh" >> "$LOG_FILE" 2>&1
    echo "[$TIMESTAMP] Backup concluído. Próximo em 1 hora." >> "$LOG_FILE"
    sleep 3600  # Aguarda 1 hora
done
