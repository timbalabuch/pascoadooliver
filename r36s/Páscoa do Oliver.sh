#!/bin/bash
# Páscoa do Oliver (LÖVE). Fica em /roms/ports; o jogo em /roms/ports/pascoadooliver.
cd /roms/ports/pascoadooliver || exit 1
LD_LIBRARY_PATH="/opt/love2d/lib:$LD_LIBRARY_PATH" \
SDL_GAMECONTROLLERCONFIG_FILE=/opt/love2d/gamecontrollerdb.txt \
  /opt/love2d/love . > /roms/ports/pascoadooliver/log.txt 2>&1
