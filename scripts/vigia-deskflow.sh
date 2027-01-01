#!/bin/sh
# Vigia do DeskFlow Faria: se o deskflow-core morrer (ex.: prompt de senha
# derrubando o event tap), reinicia sozinho. Roda a cada 30s via LaunchAgent
# com.sca.deskflow-vigia. O modo (server/client) vem do config.json do app.
set -u

if pgrep -x deskflow-core >/dev/null 2>&1; then
    exit 0
fi

BIN="$HOME/Applications/DeskFlowFaria.app/Contents/MacOS/deskflow-core"
[ -x "$BIN" ] || exit 0

MODO="client"
CFG="$HOME/Library/Application Support/DeskflowSCA/config.json"
if [ -f "$CFG" ]; then
    # servidorID == localID => esta máquina é o servidor
    SERVIDOR=$(grep -o '"servidorID"[[:space:]]*:[[:space:]]*"[^"]*"' "$CFG" | head -1 | sed 's/.*"\([^"]*\)"$/\1/')
    LOCAL=$(grep -o '"localID"[[:space:]]*:[[:space:]]*"[^"]*"' "$CFG" | head -1 | sed 's/.*"\([^"]*\)"$/\1/')
    if [ -n "$SERVIDOR" ] && [ "$SERVIDOR" = "$LOCAL" ]; then
        MODO="server"
    fi
fi

echo "[$(date '+%Y-%m-%d %H:%M:%S')] vigia: deskflow-core ausente, reiniciando como $MODO" >> /tmp/deskflow-sca.log
nohup "$BIN" "$MODO" >>/tmp/deskflow-sca.log 2>&1 &
exit 0
