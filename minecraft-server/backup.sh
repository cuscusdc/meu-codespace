#!/bin/bash
# backup.sh - Cria um backup do mundo e configurações do servidor
# Mantém os últimos 5 backups automaticamente

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

BACKUP_DIR="$SERVER_DIR/backups"
WORLD_DIR="$SERVER_DIR/world"
CONFIG_DIR="$SERVER_DIR/config"
MODS_DIR="$SERVER_DIR/mods"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_NAME="backup_$TIMESTAMP"
BACKUP_FILE="$BACKUP_DIR/$BACKUP_NAME.tar.gz"

mkdir -p "$BACKUP_DIR"

echo "💾 Criando backup: $BACKUP_NAME"

# Verifica se o servidor está rodando para avisar sobre consistência
if [ -f "$SERVER_DIR/server.pid" ]; then
    SERVER_PID=$(cat "$SERVER_DIR/server.pid")
    if kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "⚠️  Servidor está em execução. O backup inclui arquivos em uso."
        echo "   Para consistência completa, pare o servidor antes do backup."
    fi
fi

# Cria o backup incluindo mundo, configs, mods e eula
tar -czf "$BACKUP_FILE" \
    -C "$SERVER_DIR" \
    world/ \
    config/ \
    mods/ \
    eula.txt \
    server.properties \
    2>/dev/null

if [ $? -eq 0 ]; then
    BACKUP_SIZE=$(du -h "$BACKUP_FILE" | cut -f1)
    echo "✅ Backup criado: $BACKUP_FILE ($BACKUP_SIZE)"

    # Mantém apenas os últimos 5 backups
    echo "🧹 Limpando backups antigos (mantendo os últimos 5)..."
    cd "$BACKUP_DIR" || exit 1
    ls -t backup_*.tar.gz 2>/dev/null | tail -n +6 | while read old_backup; do
        echo "   Removendo: $old_backup"
        rm -f "$old_backup"
    done

    # Mostra backups restantes
    echo "📦 Backups disponíveis:"
    ls -t backup_*.tar.gz 2>/dev/null | head -5 | while read b; do
        echo "   $b"
    done
else
    echo "❌ Falha ao criar backup."
    exit 1
fi
