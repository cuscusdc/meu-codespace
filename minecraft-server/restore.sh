#!/bin/bash
# restore.sh - Restaura um backup do servidor
# Uso: ./restore.sh <arquivo_backup.tar.gz>
#      ./restore.sh list  (lista backups disponíveis)

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

BACKUP_DIR="$SERVER_DIR/backups"

if [ "$1" = "list" ] || [ -z "$1" ]; then
    echo "📦 Backups disponíveis:"
    if [ -d "$BACKUP_DIR" ]; then
        ls -t "$BACKUP_DIR"/backup_*.tar.gz 2>/dev/null | while read b; do
            echo "   $(basename "$b")"
        done
    else
        echo "   Nenhum backup encontrado."
    fi
    if [ -z "$1" ]; then
        exit 0
    fi
fi

BACKUP_FILE="$1"

# Se não é caminho absoluto, procura na pasta de backups
if [[ ! "$BACKUP_FILE" = /* ]]; then
    BACKUP_FILE="$BACKUP_DIR/$BACKUP_FILE"
fi

if [ ! -f "$BACKUP_FILE" ]; then
    echo "❌ Arquivo de backup não encontrado: $BACKUP_FILE"
    echo "   Use './restore.sh list' para ver backups disponíveis."
    exit 1
fi

echo "⚠️  AVISO: Isso substituirá o mundo e configurações atuais."
echo "   Backup: $BACKUP_FILE"
read -p "   Tem certeza que deseja continuar? (digite 'CONFIRMAR'): " CONFIRM

if [ "$CONFIRM" != "CONFIRMAR" ]; then
    echo "❌ Restauração cancelada."
    exit 1
fi

# Para o servidor se estiver rodando
PID_FILE="$SERVER_DIR/server.pid"
if [ -f "$PID_FILE" ]; then
    SERVER_PID=$(cat "$PID_FILE")
    if kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "🛑 Parando o servidor antes da restauração..."
        "$SERVER_DIR/stop.sh"
        sleep 2
    fi
fi

# Faz um backup do estado atual antes de restaurar
CURRENT_BACKUP="$BACKUP_DIR/pre_restore_$(date +%Y%m%d_%H%M%S).tar.gz"
echo "💾 Fazendo backup de segurança do estado atual: $CURRENT_BACKUP"
tar -czf "$CURRENT_BACKUP" -C "$SERVER_DIR" world/ config/ mods/ eula.txt server.properties 2>/dev/null

# Remove dados atuais
echo "🗑️  Removendo dados atuais..."
rm -rf "$SERVER_DIR/world" "$SERVER_DIR/config"

# Restaura do backup
echo "📦 Restaurando backup: $(basename "$BACKUP_FILE")"
tar -xzf "$BACKUP_FILE" -C "$SERVER_DIR"

if [ $? -eq 0 ]; then
    echo "✅ Restauração concluída com sucesso!"
    echo "   Use './start.sh' para iniciar o servidor."
else
    echo "❌ Falha na restauração."
    exit 1
fi
