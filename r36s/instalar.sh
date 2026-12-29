#!/bin/bash
# Instala no R36S pelo USB Link: jogo + imagens/sons da versão web + atalho na pasta Ports.
set -e
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$AQUI/.."
# Console no SSH: R36S_HOST (padrão "r36s"); R36S_SSH_CONFIG opcional (arquivo de config do ssh).
SSH=(ssh ${R36S_SSH_CONFIG:+-F "$R36S_SSH_CONFIG"} "${R36S_HOST:-r36s}")
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/pascoadooliver"
cp "$AQUI"/jogo/*.lua "$AQUI"/jogo/*.ogg "$TMP/pascoadooliver/"
cp "$RAIZ"/*.png "$RAIZ"/*.mp3 "$TMP/pascoadooliver/"
cp "$AQUI/Páscoa do Oliver.sh" "$TMP/"
COPYFILE_DISABLE=1 tar cf - -C "$TMP" . | "${SSH[@]}" 'tar xf - -C /roms/ports --no-same-owner --no-same-permissions 2>/dev/null; chmod +x "/roms/ports/Páscoa do Oliver.sh"; ls /roms/ports/pascoadooliver | wc -l'
echo "instalado em /roms/ports"
