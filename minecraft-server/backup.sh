#!/bin/bash
# backup.sh - Cria um backup do mundo e configurações do servidor
# Mantém os últimos 5 backups automaticamente
# Garante consistência salvando o mundo antes do backup

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

# Arquivos de PID e caminhos
SERVER_PID_FILE="$SERVER_DIR/server.pid"
FIFO_FILE="$SERVER_DIR/server.fifo"
BACKUP_DIR="$SERVER_DIR/backups"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_NAME="backup_$TIMESTAMP"
BACKUP_FILE="$BACKUP_DIR/$BACKUP_NAME.tar.gz"

mkdir -p "$BACKUP_DIR"

echo "💾 Criando backup: $BACKUP_NAME"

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

# Salva o mundo se o servidor estiver rodando (consistência do backup)
SERVER_PID=""
if [ -f "$SERVER_PID_FILE" ]; then
    SERVER_PID=$(cat "$SERVER_PID_FILE")
fi
if [ -z "$SERVER_PID" ] || ! is_running "$SERVER_PID"; then
    FOUND_PID=$(pgrep -f "fabric-server-launch.jar" 2>/dev/null | head -1)
    if [ -n "$FOUND_PID" ]; then
        SERVER_PID="$FOUND_PID"
    fi
fi

if [ -n "$SERVER_PID" ] && is_running "$SERVER_PID"; then
    echo "💾 Salvando o mundo antes do backup (consistência)..."
    mc_command "save-all"
    sleep 3
    echo "   Mundo salvo."
else
    echo "⚠️  Servidor não está rodando. Fazendo backup dos arquivos atuais."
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
        echo "   $(basename "$b")"
    done
else
    echo "❌ Falha ao criar backup."
    exit 1
fi
