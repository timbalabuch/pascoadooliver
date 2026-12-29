#!/bin/bash
# Roda o jogo no console com teclas simuladas e traz a foto da tela: ./testar.sh <nome> "a,espera,a"
AQUI="$(cd "$(dirname "$0")" && pwd)"
# Console no SSH: R36S_HOST (padrão "r36s"); R36S_SSH_CONFIG opcional (arquivo de config do ssh).
HOST="${R36S_HOST:-r36s}"; OPC=(${R36S_SSH_CONFIG:+-F "$R36S_SSH_CONFIG"})
mkdir -p "$AQUI/fotos"
ssh "${OPC[@]}" "$HOST" "sudo systemctl stop emulationstation; sleep 1; cd /roms/ports/pascoadooliver && PASCOA_TECLAS='$2' PASCOA_TESTE_FIM='${FIM:-}' PASCOA_SHOT=/tmp/pascoa.png LD_LIBRARY_PATH=/opt/love2d/lib SDL_GAMECONTROLLERCONFIG_FILE=/opt/love2d/gamecontrollerdb.txt timeout 60 /opt/love2d/love . > /tmp/pascoa-log.txt 2>&1; echo saida \$?; grep -a -v pageflip /tmp/pascoa-log.txt | tail -5; sudo systemctl start emulationstation"
scp -q "${OPC[@]}" "$HOST":/tmp/pascoa.png "$AQUI/fotos/$1.png" && echo "foto: fotos/$1.png"
