# Páscoa do Oliver no R36S

Versão do jogo para consoles portáteis com ArkOS (testada no R36S), feita em
[LÖVE 11](https://love2d.org). Usa as mesmas imagens e sons da versão web.

## Controles

| Botão | Ação |
|---|---|
| A (ou B, X, Y, seta para cima) | Pular / começar / jogar de novo |
| A no ar | Pulo duplo (uma vez por pulo) |
| Segurar a seta para a frente | Correr (tudo anda mais rápido e o menino avança) |
| Setas na tela inicial/final | Escolher Fácil, Normal ou Difícil |
| START | Pausar e continuar |
| SELECT + START | Sair |

## O que tem a mais que a versão web

- Pulo duplo; os ovos ficam acima da cabeça (não dá para pegar só andando) e alguns só com pulo duplo.
- Ovos em 5 cores; ovo dourado (10% dos ovos), maior e brilhante, vale 3.
- Cestinha no placar enche com os ovos pegos, cada um na sua cor.
- O Coelho da Páscoa passa aos 10 s (e a cada 20 s) soltando uma fileira de ovos.
- O céu vai de manhã a tarde e noite conforme o placar sobe.
- Medalha de ouro, prata ou bronze pelo tempo; recorde separado por dificuldade.
- Música de fundo própria, gerada por `musica/gerar_musica.py` (precisa do ffmpeg).
- Os ovos aceleram um pouco a cada ovo pego.
- Recorde de tempo guardado no console.
- Cenário andando (morros, árvores, grama), sombra, ovos balançando, estrelinhas e "+1",
  poeira ao pousar, confete na vitória.

## Instalar

Com o console acessível por SSH (no ArkOS, por exemplo, ligando o Wi-Fi ou um cabo USB),
com o usuário `ark` e um nome de host `r36s` configurado no seu `~/.ssh/config`:

```bash
./instalar.sh
```

Outro nome ou arquivo de configuração: `R36S_HOST=meu-console R36S_SSH_CONFIG=~/minha_config ./instalar.sh`.
Precisa do LÖVE 11 em `/opt/love2d` (já vem no ArkOS).

Copia o jogo para `/roms/ports/pascoadooliver` e cria `/roms/ports/Páscoa do Oliver.sh`.
O jogo aparece em **Ports** depois de reiniciar o menu.

## Desenvolvimento

- `jogo/regras.lua`: regras (pulo, ovos, pontos, tempo), sem LÖVE.
- `jogo/main.lua`: desenho, sons e controles.
- `jogo/controle.lua`: lê o mapa de botões do EmulationStation.
- `jogo/efeitos.lua`: partículas (estrelinhas, "+1", poeira, confete), sem LÖVE.
- Testes: `lua tests/regras_spec.lua && lua tests/efeitos_spec.lua`
- No console, com teclas simuladas e foto da tela: `./testar.sh <nome> "a,espera,a"`
  (`FIM=21.4 ./testar.sh ...` termina a partida sozinha, para ver a tela de vitória).
- O LuaJIT fica desligado (`jit.off()`): com ele, o LÖVE do ArkOS quebrava com
  "Segmentation fault" em 2 de cada 3 partidas longas no R36S.
