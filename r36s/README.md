# Páscoa do Oliver no R36S

Versão do jogo para consoles portáteis com ArkOS (testada no R36S), feita em
[LÖVE 11](https://love2d.org). Usa as mesmas imagens e sons da versão web.

## Controles

| Botão | Ação |
|---|---|
| A (ou B, X, Y, seta para cima) | Pular / começar / jogar de novo |
| START | Pausar e continuar |
| SELECT + START | Sair |

## Instalar

Com o console ligado ao computador (USB Link / SSH):

```bash
./instalar.sh
```

Copia o jogo para `/roms/ports/pascoadooliver` e cria `/roms/ports/Páscoa do Oliver.sh`.
O jogo aparece em **Ports** depois de reiniciar o menu.

## Desenvolvimento

- `jogo/regras.lua`: regras (pulo, ovos, pontos, tempo), sem LÖVE.
- `jogo/main.lua`: desenho, sons e controles.
- `jogo/controle.lua`: lê o mapa de botões do EmulationStation.
- Testes: `lua tests/regras_spec.lua`
- No console, com teclas simuladas e foto da tela: `./testar.sh <nome> "a,espera,a"`
