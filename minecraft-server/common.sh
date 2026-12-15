#!/bin/bash
# common.sh - Funções compartilhadas por start.sh, status.sh, stop.sh e recovery.sh
# Este arquivo é carregado com "source", não deve ser executado diretamente.
# Servidor: CUSCUSDC Survival (Fabric 1.20.1)

if [ -z "${SERVER_DIR:-}" ]; then
    SERVER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

SERVER_PID_FILE="$SERVER_DIR/server.pid"
PLAYITD_PID_FILE="$SERVER_DIR/playit/playitd.pid"
WATCHER_PID_FILE="$SERVER_DIR/backup-watcher.pid"
RECOVERY_PID_FILE="$SERVER_DIR/recovery.pid"
LOG_FILE="$SERVER_DIR/logs/server.log"
PLAYIT_LOG_FILE="$SERVER_DIR/logs/playit.log"
FIFO_FILE="$SERVER_DIR/server.fifo"
MANUAL_SHUTDOWN_MARKER="$SERVER_DIR/.manual_shutdown"
PLAYIT_BIN="$SERVER_DIR/playit/playit"
PLAYITD_BIN="$SERVER_DIR/playit/playitd"
PLAYIT_SOCKET="$SERVER_DIR/playit/playit.sock"
PLAYIT_SECRET="$SERVER_DIR/playit/playit.toml"
PUBLIC_ADDR_CACHE="$SERVER_DIR/playit/public_address.txt"

MC_PORT=$(grep -E '^server-port=' "$SERVER_DIR/server.properties" 2>/dev/null | tail -1 | cut -d= -f2 | tr -d ' \r')
[ -n "$MC_PORT" ] || MC_PORT=25565

is_running() {
    local pid="$1"
    [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null
}

read_pid_file() {
    local file="$1" pid=""
    [ -f "$file" ] && pid=$(cat "$file" 2>/dev/null | tr -d ' \r\n')
    case "$pid" in
        ''|*[!0-9]*) echo "" ;;
        *) echo "$pid" ;;
    esac
}

find_mc_pid() {
    local pid
    pid=$(read_pid_file "$SERVER_PID_FILE")
    if [ -n "$pid" ] && is_running "$pid"; then
        echo "$pid"
        return 0
    fi
    pgrep -f "fabric-server-launch.jar" 2>/dev/null | head -1
}

find_watcher_pid() {
    local pid
    pid=$(read_pid_file "$WATCHER_PID_FILE")
    if [ -n "$pid" ] && is_running "$pid"; then
        echo "$pid"
        return 0
    fi
    pgrep -f "backup-watcher.sh" 2>/dev/null | head -1
}

find_recovery_pid() {
    local pid
    pid=$(read_pid_file "$RECOVERY_PID_FILE")
    if [ -n "$pid" ] && is_running "$pid"; then
        echo "$pid"
        return 0
    fi
    pgrep -f "recovery.sh" 2>/dev/null | head -1
}

playit_status_raw() {
    [ -S "$PLAYIT_SOCKET" ] || return 1
    [ -x "$PLAYIT_BIN" ] || return 1
    timeout 5 "$PLAYIT_BIN" --socket-path="$PLAYIT_SOCKET" status 2>&1
}

playit_status_field() {
    local key="$1" raw
    raw=$(playit_status_raw) || return 1
    printf '%s\n' "$raw" | sed -n "s/^ *${key}: //p" | head -1
}

playit_daemon_running() {
    local phase
    phase=$(playit_status_field "Phase") || return 1
    [ "$phase" = "running" ]
}

find_playitd_pid() {
    local pid
    pid=$(playit_status_field "PID")
    if [ -n "$pid" ] && is_running "$pid"; then
        echo "$pid"
        return 0
    fi
    pid=$(read_pid_file "$PLAYITD_PID_FILE")
    if [ -n "$pid" ] && is_running "$pid"; then
        echo "$pid"
        return 0
    fi
    pgrep -f "playit/playitd" 2>/dev/null | head -1
}

file_offset() {
    local file="$1"
    if [ -f "$file" ]; then
        stat -c%s "$file" 2>/dev/null || wc -c < "$file" | tr -d ' '
    else
        echo 0
    fi
}

valid_public_addr() {
    local addr="$1"
    echo "$addr" | grep -qE '^[A-Za-z0-9][A-Za-z0-9-]*(\.[A-Za-z0-9][A-Za-z0-9-]*)*\.(tun\.)?ply\.gg(:[0-9]+)?$' && return 0
    echo "$addr" | grep -qE '^[A-Za-z0-9][A-Za-z0-9-]*(\.[A-Za-z0-9][A-Za-z0-9-]*)*\.playit\.gg(:[0-9]+)?$'
}

get_public_address() {
    local attempts="${1:-1}" attempt addr
    if [ -S "$PLAYIT_SOCKET" ] && [ -x "$PLAYIT_BIN" ]; then
        for attempt in $(seq 1 "$attempts"); do
            addr=$(timeout -k 1 5 script -qec "stty cols 180 rows 50; exec '$PLAYIT_BIN' --socket-path='$PLAYIT_SOCKET' attach" /dev/null 2>/dev/null \
                | grep -aoE '[A-Za-z0-9][A-Za-z0-9.-]*\.(tun\.)?ply\.gg(:[0-9]+)?|[A-Za-z0-9][A-Za-z0-9.-]*\.playit\.gg(:[0-9]+)?' \
                | head -1)
            if [ -n "$addr" ] && valid_public_addr "$addr"; then
                mkdir -p "$(dirname "$PUBLIC_ADDR_CACHE")"
                echo "$addr" > "$PUBLIC_ADDR_CACHE"
                echo "$addr"
                return 0
            fi
        done
    fi
    if [ -f "$PUBLIC_ADDR_CACHE" ]; then
        addr=$(cat "$PUBLIC_ADDR_CACHE" 2>/dev/null | tr -d ' \r\n')
        if [ -n "$addr" ] && valid_public_addr "$addr" && playit_daemon_running; then
            echo "$addr"
            return 0
        fi
    fi
    return 1
}

mc_done_since() {
    local offset="${1:-0}"
    [ -f "$LOG_FILE" ] || return 1
    tail -c "+$((offset + 1))" "$LOG_FILE" 2>/dev/null | grep -aq 'Done ('
}

mc_is_done_current() {
    [ -f "$LOG_FILE" ] || return 1
    awk '/Starting Minecraft server on/ {done=0} /Done \(/ {done=1} END {exit !done}' "$LOG_FILE" 2>/dev/null
}

port_listening() {
    local port="${1:-$MC_PORT}"
    if command -v ss >/dev/null 2>&1; then
        ss -ltn 2>/dev/null | grep -qE "[:.]${port}[[:space:]]" && return 0
        return 1
    fi
    (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null
}

slp_probe() {
    local host="$1" port="${2:-$MC_PORT}"
    command -v python3 >/dev/null 2>&1 || return 1
    python3 - "$host" "$port" <<'PY'
import socket, struct, sys

host, port = sys.argv[1], int(sys.argv[2])

def varint(n):
    out = b""
    n &= 0xFFFFFFFF
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out += bytes([b | 0x80])
        else:
            out += bytes([b])
            return out

def read_varint(s):
    n = 0
    for i in range(5):
        b = s.recv(1)
        if not b:
            raise IOError("eof")
        n |= (b[0] & 0x7F) << (7 * i)
        if not b[0] & 0x80:
            return n
    raise IOError("varint too long")

try:
    infos = socket.getaddrinfo(host, port, socket.AF_INET, socket.SOCK_STREAM)
    if not infos:
        sys.exit(1)
    fam, typ, proto, _, addr = infos[0]
    s = socket.create_connection(addr, timeout=5)
    s.settimeout(5)
    hs = varint(0) + varint(47) + varint(len(host)) + host.encode() + struct.pack(">H", port) + varint(1)
    s.sendall(varint(len(hs)) + hs)
    s.sendall(varint(1) + varint(0))
    read_varint(s)
    pid = read_varint(s)
    if pid != 0:
        sys.exit(1)
    slen = read_varint(s)
    data = b""
    while len(data) < slen:
        chunk = s.recv(min(65536, slen - len(data)))
        if not chunk:
            break
        data += chunk
    s.close()
    sys.exit(0 if b'"version"' in data else 1)
except Exception:
    sys.exit(1)
PY
}

mc_responding() {
    slp_probe "127.0.0.1" "$MC_PORT"
}

tunnel_forwarding_ok() {
    local addr="$1" host port
    host="${addr%%:*}"
    if [ "$addr" != "$host" ]; then
        port="${addr##*:}"
    else
        port="$MC_PORT"
    fi
    [ -n "$host" ] || return 1
    slp_probe "$host" "$port"
}

playit_ipv6_unreachable_but_ipv4() {
    [ -f "$PLAYIT_LOG_FILE" ] || return 1
    tail -n 100 "$PLAYIT_LOG_FILE" 2>/dev/null | grep -q 'NetworkUnreachable' \
        && tail -n 100 "$PLAYIT_LOG_FILE" 2>/dev/null | grep -q 'playit connected'
}

# Mantém o FIFO do console aberto (RDWR) enquanto o Java estiver vivo.
# Sem isso, o primeiro escritor que fecha (ex.: save-all do backup) gera EOF
# no stdin do Java e comandos posteriores (stop etc.) nunca são lidos.
start_fifo_holder() {
    local java_pid="$1"
    [ -n "$java_pid" ] && is_running "$java_pid" || return 1
    pgrep -f "$FIFO_FILE" >/dev/null 2>&1 && return 0
    setsid bash -c 'exec 3<>"$1"; while kill -0 "$2" 2>/dev/null; do sleep 5; done' _ "$FIFO_FILE" "$java_pid" >/dev/null 2>&1 &
}
