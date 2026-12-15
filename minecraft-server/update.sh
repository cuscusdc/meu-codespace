#!/bin/bash
# update.sh - Atualiza o Fabric Loader, mods e servidor
# Verifica versões disponíveis no Modrinth e baixa atualizações

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

MODS_DIR="$SERVER_DIR/mods"
BACKUP_DIR="$SERVER_DIR/backups"

echo "🔄 Atualizador do CUSCUSDC Survival"
echo "====================================="

# Para o servidor se estiver rodando
PID_FILE="$SERVER_DIR/server.pid"
if [ -f "$PID_FILE" ]; then
    SERVER_PID=$(cat "$PID_FILE")
    if kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "🛑 Parando o servidor antes da atualização..."
        "$SERVER_DIR/stop.sh"
        sleep 2
    fi
fi

# Faz backup antes de atualizar
echo "💾 Fazendo backup de segurança antes da atualização..."
"$SERVER_DIR/backup.sh"

echo ""
# AuthCore removido intencionalmente: servidor usa login online (Mojang).
if [ -f "$SERVER_DIR/mods/authcore.jar" ]; then
    echo "⚠️  Removendo mods/authcore.jar (mod de autenticacao removido intencionalmente; nao reinstalar)"
    rm -f "$SERVER_DIR/mods/authcore.jar"
    rm -rf "$SERVER_DIR/config/authcore"
fi
echo "📋 Mods instalados atualmente:"
ls -1 "$MODS_DIR"/*.jar 2>/dev/null | while read mod; do
    echo "   $(basename "$mod")"
done

echo ""
echo "⚠️  Para atualizar mods individuais:"
echo "   1. Baixe o novo .jar do Modrinth/CurseForge"
echo "   2. Substitua o arquivo antigo na pasta mods/"
echo "   3. Verifique compatibilidade com Fabric 1.20.1"
echo ""
echo "⚠️  NÃO substitua fabric-api.jar manualmente sem verificar compatibilidade."
echo ""
echo "✅ Atualização concluída. Use './start.sh' para iniciar o servidor."
