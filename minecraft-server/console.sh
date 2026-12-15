#!/bin/bash
# console.sh - Acompanha logs e envia comandos administrativos ao Minecraft
# Servidor: CUSCUSDC Survival (Fabric 1.20.1)

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

LOG_FILE="$SERVER_DIR/logs/server.log"
FIFO_FILE="$SERVER_DIR/server.fifo"

if [ ! -f "$LOG_FILE" ]; then
    echo "❌ Arquivo de log não encontrado: $LOG_FILE"
    echo "   Inicie o servidor primeiro com ./start.sh"
    exit 1
fi

# Verifica se o servidor está rodando
SERVER_RUNNING=false
if [ -f "$SERVER_DIR/server.pid" ]; then
    SERVER_PID=$(cat "$SERVER_DIR/server.pid")
    if kill -0 "$SERVER_PID" 2>/dev/null; then
        SERVER_RUNNING=true
    fi
fi

echo "📋 Console do servidor CUSCUSDC Survival"
echo "   Arquivo de log: $LOG_FILE"
if [ "$SERVER_RUNNING" = true ]; then
    echo "   Servidor Minecraft: em execução (PID: $SERVER_PID)"
else
    echo "   Servidor Minecraft: não está em execução"
fi
echo "   Comandos digitados aqui serão enviados ao Minecraft (se o FIFO estiver ativo)."
echo "   Digite 'sair' ou pressione Ctrl+C para sair."
echo "----------------------------------------"

# Mostra as últimas 50 linhas do log
tail -50 "$LOG_FILE"

# Se o servidor estiver rodando e o FIFO existir, permite enviar comandos
if [ "$SERVER_RUNNING" = true ] && [ -p "$FIFO_FILE" ]; then
    echo ""
    echo "💡 Modo interativo ativo. Digite comandos do Minecraft (ex: save-all, op, say, etc.):"
    echo ""

    # Inicia tail -f em background para mostrar novos logs
    tail -f "$LOG_FILE" &
    TAIL_PID=$!

    # Loop para ler comandos do usuário
    while read -r cmd; do
        case "$cmd" in
            sair|exit|quit)
                echo "Saindo do console..."
                break
                ;;
            "")
                ;;
            *)
                # Envia o comando para o Minecraft via FIFO
                echo "$cmd" > "$FIFO_FILE"
                ;;
        esac
    done

    # Mata o tail -f ao sair
    kill "$TAIL_PID" 2>/dev/null
    wait "$TAIL_PID" 2>/dev/null
else
    echo ""
    echo "⚠️  Modo interativo não disponível (servidor não rodando ou FIFO inativo)."
    echo "   Acompanhando logs estáticos apenas."
    echo ""
    echo "   Pressione Ctrl+C para sair."
    tail -f "$LOG_FILE"
fi
