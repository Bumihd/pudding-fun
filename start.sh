#!/usr/bin/env bash
# Startet Pudding Fun: den Desktop-Hund mit Minigames. Kein Python, keine Kamera, kein Mikrofon,
# kein LLM, kein Netzwerk. Rechtsklick auf den Hund → Beenden (oder Strg+C hier).
#
#   ./start.sh              Hund starten (baut den Swift-Helper beim ersten Mal)
#   ./start.sh --sprites    Sprites neu erzeugen (überschreibt eigene PNGs! braucht uv)
#
# Godot-Pfad ggf. per GODOT=/Applications/Godot.app/Contents/MacOS/Godot ./start.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
HELPER="$ROOT/helper/pudding-desktop"

find_godot() {
  if [[ -n "${GODOT:-}" ]]; then echo "$GODOT"; return 0; fi
  for c in godot godot4; do
    if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return 0; fi
  done
  for app in /Applications/Godot*.app "$HOME"/Applications/Godot*.app; do
    if [[ -x "$app/Contents/MacOS/Godot" ]]; then echo "$app/Contents/MacOS/Godot"; return 0; fi
  done
  return 1
}

make_sprites() {
  local uv
  uv="$(command -v uv || echo "$HOME/.local/bin/uv")"
  if [[ ! -x "$uv" ]]; then
    echo "Für die Sprites braucht es uv (https://docs.astral.sh/uv/)." >&2
    exit 1
  fi
  "$uv" run "$ROOT/art/generate_sprites.py"
  "$uv" run "$ROOT/art/generate_game_sprites.py"
  "$uv" run "$ROOT/art/generate_sounds.py"
}

if [[ "${1:-}" == "--sprites" ]]; then
  make_sprites
  exit 0
fi

# Swift-Helper (Fensterkanten, Pausen-Erinnerung) bauen, wenn er fehlt oder älter als der Code ist
if [[ ! -x "$HELPER" || "$ROOT/helper/desktop.swift" -nt "$HELPER" ]]; then
  if command -v swiftc >/dev/null 2>&1; then
    echo "[helper] Baue den Desktop-Helper (einmalig, ca. 20 s) ..."
    swiftc -O "$ROOT/helper/desktop.swift" -o "$HELPER" || echo "[helper] Bauen fehlgeschlagen, Pudding bleibt am Boden."
  else
    echo "[helper] swiftc fehlt (xcode-select --install), Pudding bleibt am Boden."
  fi
fi

if [[ ! -f "$ROOT/pet/sprites/idle_0.png" || ! -f "$ROOT/pet/sprites/game/cat_grey_0.png" ]]; then
  make_sprites
fi

GODOT_BIN="$(find_godot)" || {
  echo "Godot 4 nicht gefunden. Installieren: https://godotengine.org/download/macos/" >&2
  exit 1
}

echo "[pet] Pudding Fun startet. Doppelklick auf den Hund = Spiele, Rechtsklick = Menü."
exec "$GODOT_BIN" --path "$ROOT/pet"
