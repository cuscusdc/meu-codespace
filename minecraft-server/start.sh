#!/bin/bash
# start.sh - Inicia o servidor Minecraft Fabric em segundo plano
# Servidor: CUSCUSDC Survival (Fabric 1.20.1)

SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SERVER_DIR" || exit 1

PID_FILE="$SERVER_DIR/server.pid"
PLAYIT_PID_FILE="$SERVER_DIR/playit/playit.pid"
LOG_FILE="$SERVER_DIR/logs/server.log"
PLAYIT_LOG_FILE="$SERVER_DIR/logs/playit.log"
JAVA_CMD="${JAVA_HOME:-/usr/local/sdkman/candidates/java/current}/bin/java"
PLAYIT_BIN="$SERVER_DIR/playit/playit"

# Detecta Java disponível
if [ -z "$JAVA_HOME" ] || [ ! -x "$JAVA_CMD" ]; then
    JAVA_CMD="java"
fi

# Verifica se já está rodando
if [ -f "$PID_FILE" ]; then
    OLD_PID=$(cat "$PID_FILE")
    if kill -0 "$OLD_PID" 2>/dev/null; then
        echo "⚠️  O servidor já está em execução (PID: $OLD_PID)"
        exit 1
    else
        rm -f "$PID_FILE"
    fi
fi

# Verifica EULA
if ! grep -q "^eula=true" eula.txt 2>/dev/null; then
    echo "❌ EULA não aceita. Edite eula.txt e defina eula=true"
    echo "   Leia o EULA em: https://account.mojang.com/documents/minecraft_eula"
    exit 1
fi

# Detecta memória disponível e configura JVM
TOTAL_RAM_MB=$(free -m | awk '/^Mem:/ {print $2}')
if [ "$TOTAL_RAM_MB" -gt 14000 ]; then
    MAX_HEAP="4G"
    INIT_HEAP="2G"
elif [ "$TOTAL_RAM_MB" -gt 7000 ]; then
    MAX_HEAP="3G"
    INIT_HEAP="1536M"
else
    MAX_HEAP="2G"
    INIT_HEAP="1G"
fi

echo "🚀 Iniciando CUSCUSDC Survival..."
echo "   Diretório: $SERVER_DIR"
echo "   Java: $($JAVA_CMD -version 2>&1 | head -1)"
echo "   Memória: $INIT_HEAP / $MAX_HEAP"
echo "   Logs: $LOG_FILE"

# Inicia o servidor em segundo plano com setsid
setsid $JAVA_CMD \
    -Xms$INIT_HEAP \
    -Xmx$MAX_HEAP \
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
    -XX:MaxMetaspaceSize=256M \
    -XX:+UseStringDeduplication \
    -jar fabric-server-launch.jar nogui \
    >> "$LOG_FILE" 2>&1 &

SERVER_PID=$!
echo $SERVER_PID > "$PID_FILE"

# Aguarda um pouco e verifica se iniciou
sleep 5
if kill -0 "$SERVER_PID" 2>/dev/null; then
    echo "✅ Servidor iniciado com PID: $SERVER_PID"
    echo "   Use './console.sh' para acessar o console"
    echo "   Use './status.sh' para verificar o status"
    echo "   Use './stop.sh' para parar o servidor"
else
    echo "❌ Falha ao iniciar o servidor. Verifique os logs em $LOG_FILE"
    rm -f "$PID_FILE"
    exit 1
fi

# Inicia o agente Playit.gg para túnel público (se disponível)
if [ -f "$PLAYIT_BIN" ] && [ -x "$PLAYIT_BIN" ]; then
    echo ""
    echo "🌐 Iniciando agente Playit.gg para túnel público..."
    # Aguarda o servidor estar pronto (porta 25565)
    sleep 10
    setsid "$PLAYIT_BIN" >> "$PLAYIT_LOG_FILE" 2>&1 &
    PLAYIT_PID=$!
    echo $PLAYIT_PID > "$PLAYIT_PID_FILE"
    sleep 5
    if kill -0 "$PLAYIT_PID" 2>/dev/null; then
        echo "✅ Agente Playit.gg iniciado com PID: $PLAYIT_PID"
        echo "   Logs do Playit: $PLAYIT_LOG_FILE"
        echo "   Aguarde o agente exibir o endereço público no console/logs"
    else
        echo "⚠️  Falha ao iniciar o agente Playit.gg. Verifique: $PLAYIT_LOG_FILE"
        rm -f "$PLAYIT_PID_FILE"
    fi
else
    echo ""
    echo "⚠️  Agente Playit.gg não encontrado em: $PLAYIT_BIN"
    echo "   Execute './playit-setup.sh' para baixar e configurar o agente."
    echo "   Sem o agente, o servidor só será acessível localmente."
fi
