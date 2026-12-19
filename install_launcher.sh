#!/usr/bin/env bash
# Legt "Pudding Fun.command" auf den Schreibtisch: Doppelklick startet den Hund mit Minigames.
# Das Terminal-Fenster dazu offen lassen; Rechtsklick auf den Hund → Beenden.
#
#   ./install_launcher.sh            nach ~/Desktop
#   ./install_launcher.sh <ordner>   woanders hin
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
DEST="${1:-$HOME/Desktop}/Pudding Fun.command"

cat > "$DEST" <<EOF
#!/bin/bash
# Startet Pudding Fun. Fenster offen lassen, Rechtsklick auf den Hund → Beenden.
cd "$ROOT" || { echo "Projektordner fehlt: $ROOT"; read -r; exit 1; }
./start.sh "\$@"
echo
echo "Pudding ist beendet. Dieses Fenster kann zu."
EOF
chmod +x "$DEST"

# Symbol: Pudding beim Jubeln (der Helper kann Finder-Symbole setzen)
HELPER="$ROOT/helper/pudding-desktop"
if [[ ! -x "$HELPER" ]] && command -v swiftc >/dev/null 2>&1; then
  swiftc -O "$ROOT/helper/desktop.swift" -o "$HELPER" || true
fi
[[ -x "$HELPER" ]] && "$HELPER" --set-icon "$ROOT/pet/sprites/cheer_2.png" "$DEST" || true
echo "Angelegt: $DEST"
