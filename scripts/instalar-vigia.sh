#!/bin/sh
# Instala o vigia do DeskFlow Faria (restart automático do deskflow-core)
# na máquina atual. Uso: ./instalar-vigia.sh
set -e

DIR="$HOME/Library/Application Support/DeskflowSCA"
mkdir -p "$DIR"
cp "$(dirname "$0")/vigia-deskflow.sh" "$DIR/vigia-deskflow.sh"
chmod +x "$DIR/vigia-deskflow.sh"

sed "s|/Users/USER|$HOME|g" "$(dirname "$0")/com.sca.deskflow-vigia.plist" \
    > "$HOME/Library/LaunchAgents/com.sca.deskflow-vigia.plist"

launchctl unload "$HOME/Library/LaunchAgents/com.sca.deskflow-vigia.plist" 2>/dev/null || true
launchctl load "$HOME/Library/LaunchAgents/com.sca.deskflow-vigia.plist"
echo "vigia instalado em $(hostname)"
