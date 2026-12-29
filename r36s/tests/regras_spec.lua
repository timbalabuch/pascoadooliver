-- Testes das regras do jogo (rodam com lua puro, sem LÖVE): lua tests/regras_spec.lua
package.path = "jogo/?.lua;" .. package.path
local Regras = require("regras")
local falhas, total = 0, 0
local function teste(nome, f)
  total = total + 1
  local ok, err = pcall(f)
  if not ok then falhas = falhas + 1; print("FALHOU: " .. nome .. "\n  " .. tostring(err)) end
end
local function igual(a, b, msg) if a ~= b then error((msg or "") .. " esperado " .. tostring(b) .. ", veio " .. tostring(a), 2) end end
local function perto(a, b, tol, msg) if math.abs(a - b) > (tol or 1) then error((msg or "") .. " esperado ~" .. b .. ", veio " .. a, 2) end end
local function fixo(v) return function() return v end end
local function passar(j, seg) local ev = {} for _ = 1, math.floor(seg * 100 + 0.5) do for _, e in ipairs(j:atualizar(0.01)) do ev[#ev + 1] = e end end return ev end
local function tem(lista, x) for _, v in ipairs(lista) do if v == x then return true end end return false end

teste("começa na tela inicial, sem pontos", function()
  local j = Regras.novo(fixo(0)); igual(j.fase, "inicio"); igual(j.pontos, 0); igual(#j.ovos, 0) end)
teste("comecar vai para o jogo e zera tudo", function()
  local j = Regras.novo(fixo(0)); j:comecar(); igual(j.fase, "jogando"); igual(j.tempo, 0); igual(j.altura, 0) end)
teste("na tela inicial não pula", function() igual(Regras.novo(fixo(0)):pular(), false) end)

teste("pulo sobe até ~190 px na metade e volta ao chão em 1,1 s", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  igual(j:pular(), "pulo")
  passar(j, 0.55); perto(j.altura, Regras.ALTURA_PULO, 4, "no topo")
  passar(j, 0.56); igual(j.altura, 0, "no chão"); igual(j.no_ar, false)
  igual(j:pular(), "pulo", "no chão pula de novo")
end)

teste("primeiro ovo aparece em 1,8 s, à direita da tela, e anda para a esquerda", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  passar(j, 1.7); igual(#j.ovos, 0)
  passar(j, 0.11); igual(#j.ovos, 1)
  local x = j.ovos[1].x; assert(x >= Regras.W - 5, "nasce fora da tela à direita")
  passar(j, 1); perto(j.ovos[1].x, x - Regras.VELOCIDADE, 3)
end)

teste("pulo duplo: no ar, A de novo sobe mais; um terceiro não", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j:pular(); passar(j, 0.55)
  igual(j:pular(), "duplo"); igual(j:pular(), false, "só um pulo duplo")
  passar(j, 0.45); assert(j.altura > Regras.ALTURA_PULO + 80, "subiu além do pulo simples: " .. j.altura)
  passar(j, 3); igual(j.altura, 0); igual(j:pular(), "pulo", "no chão recarrega o duplo")
end)

teste("pousar avisa (para a poeira)", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j:pular(); local ev = passar(j, 1.2); assert(tem(ev, "pousou"))
end)

-- Ovos: nenhum dá para pegar só andando; os altos pedem pulo duplo.
local P, O = Regras.PERSONAGEM, Regras.OVO
local function ovo_com(r_tipo, r_altura)
  local seq, i = {0, r_tipo, r_altura}, 0 -- x, tipo, altura
  local j = Regras.novo(function() i = i + 1; return seq[(i - 1) % 3 + 1] end)
  j:comecar(); passar(j, 1.81); return j.ovos[1]
end
teste("ovo normal fica acima da cabeça, ao alcance do pulo simples", function()
  local baixo, alto = ovo_com(0.9, 0), ovo_com(0.9, 0.999)
  igual(baixo.tipo, "normal")
  assert(baixo.altura > P.h, "acima da cabeça: " .. baixo.altura)
  assert(alto.altura + Regras.MARGEM < Regras.ALTURA_PULO + P.h, "pulo simples alcança: " .. alto.altura)
end)
teste("ovo alto só com pulo duplo", function()
  local o = ovo_com(0.2, 0)
  igual(o.tipo, "alto"); assert(o.altura + Regras.MARGEM > Regras.ALTURA_PULO + P.h, "fora do pulo simples: " .. o.altura)
  local alto = ovo_com(0.2, 0.999)
  assert(alto.altura + O.h <= Regras.H - Regras.CHAO - 50, "abaixo do placar")
  assert(alto.altura + Regras.MARGEM < Regras.altura_maxima() + P.h, "pulo duplo alcança")
end)
teste("ovo dourado é raro (10%)", function() igual(ovo_com(0.05, 0.5).tipo, "dourado") end)

teste("ovo dourado vale 3 e avisa", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  j.ovos[1] = {x = P.x, altura = 20, tipo = "dourado"}
  local ev = passar(j, 0.01); igual(j.pontos, 3); assert(tem(ev, "dourado"))
end)
teste("placar não passa da meta", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j.pontos = 9
  j.ovos[1] = {x = P.x, altura = 20, tipo = "dourado"}; passar(j, 0.01); igual(j.pontos, Regras.META); igual(j.fase, "fim")
end)

teste("ovos ficam mais rápidos conforme o placar sobe", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  local v0 = j:velocidade(); j.pontos = 9
  assert(j:velocidade() > v0 * 1.3, "mais rápido"); assert(j:velocidade() < v0 * 1.5, "mas não demais")
end)

teste("recorde: primeiro tempo vira recorde; menor tempo bate", function()
  local r, bateu = Regras.recorde(nil, 20.0); igual(r, 20.0); igual(bateu, true)
  r, bateu = Regras.recorde(18.0, 20.0); igual(r, 18.0); igual(bateu, false)
  r, bateu = Regras.recorde(18.0, 15.5); igual(r, 15.5); igual(bateu, true)
end)

teste("ovo muito perto do anterior não nasce", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  j.ovos[1] = {x = Regras.W - 10, altura = 300}
  j.prox_ovo = 0.001; passar(j, 0.01); igual(#j.ovos, 1)
end)

teste("encostar no ovo coleta: ponto, som e ovo some", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  j.ovos[1] = {x = Regras.PERSONAGEM.x, altura = 20}
  local ev = passar(j, 0.01)
  igual(j.pontos, 1); igual(#j.ovos, 0); assert(tem(ev, "coletou"))
end)

teste("ovo acima da cabeça não é pego andando, mas é pego pulando", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  j.ovos[1] = {x = Regras.PERSONAGEM.x + 600, altura = 125}
  j.ovos[1].x = Regras.PERSONAGEM.x; passar(j, 0.01); igual(j.pontos, 0, "andando")
  j.ovos = {{x = Regras.PERSONAGEM.x, altura = 125}}; j:pular(); passar(j, 0.3); igual(j.pontos, 1, "pulando")
end)

teste("ovo que sai pela esquerda some sem ponto", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  j.ovos[1] = {x = -Regras.OVO.w + 1, altura = 300}; passar(j, 0.05); igual(#j.ovos, 0); igual(j.pontos, 0)
end)

teste("10 ovos termina o jogo e guarda o tempo", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j.pontos = 9; passar(j, 2)
  j.ovos = {{x = Regras.PERSONAGEM.x, altura = 20}}
  local ev = passar(j, 0.01)
  igual(j.fase, "fim"); assert(tem(ev, "venceu")); perto(j.tempo_final, 2.01, 0.02)
  local t = j.tempo; passar(j, 1); igual(j.tempo, t, "relógio para no fim")
end)

teste("pausa congela relógio, ovos e pulo", function()
  local j = Regras.novo(fixo(0)); j:comecar(); passar(j, 2); j:pular(); passar(j, 0.2)
  j:pausar(); igual(j.fase, "pausado")
  local t, x, a = j.tempo, j.ovos[1].x, j.altura
  passar(j, 1); igual(j.tempo, t); igual(j.ovos[1].x, x); igual(j.altura, a); igual(j:pular(), false)
  j:pausar(); igual(j.fase, "jogando")
end)

teste("andando, o menino troca de quadro a cada 0,2 s; no ar usa o de pulo", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  igual(j:quadro(), 1); passar(j, 0.21); igual(j:quadro(), 2); passar(j, 0.2); igual(j:quadro(), 1)
  j:pular(); passar(j, 0.1); igual(j:quadro(), "pulo")
end)

teste("recomeçar depois do fim zera", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j.pontos = 10; j.fase = "fim"; j:comecar()
  igual(j.pontos, 0); igual(#j.ovos, 0); igual(j.fase, "jogando") end)

-- Cores dos ovos (o dourado não tem cor: ele é dourado)
local function primeiro_ovo(seq)
  local i = 0
  local j = Regras.novo(function() i = i + 1; return seq[(i - 1) % #seq + 1] end)
  j:comecar(); passar(j, 1.81); return j.ovos[1]
end
teste("ovo comum ganha uma das cores", function()
  local o = primeiro_ovo({0, 0.9, 0.5, 0}); igual(o.cor, 1)
  local u = primeiro_ovo({0, 0.9, 0.5, 0.999}); igual(u.cor, #Regras.CORES)
  assert(#Regras.CORES >= 4, "pelo menos 4 cores")
end)
teste("ovo dourado não tem cor e é maior", function()
  local o = primeiro_ovo({0, 0.05, 0.5, 0.5}); igual(o.tipo, "dourado"); igual(o.cor, nil)
  local w, h = Regras.tamanho_ovo(o); assert(w > Regras.OVO.w * 1.2 and h > Regras.OVO.h * 1.2, "maior")
  local w2 = Regras.tamanho_ovo({tipo = "normal"}); igual(w2, Regras.OVO.w)
end)
teste("ovo dourado maior também é mais fácil de pegar", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  -- encosta só pela parte que o ovo maior tem a mais
  j.ovos = {{x = P.x + P.w + 2, altura = 20, tipo = "dourado"}}
  passar(j, 0.01); igual(j.pontos, 3)
end)

-- Correr com a seta para a frente
teste("segurando a seta, tudo anda mais rápido", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  local v0 = j:velocidade(); j:correr(true); passar(j, 1)
  assert(j:velocidade() > v0 * 1.5, "mais rápido: " .. j:velocidade())
  j:correr(false); passar(j, 1); perto(j:velocidade(), v0, 1, "volta ao normal")
end)
teste("correndo, o menino avança na tela e volta ao soltar", function()
  local j = Regras.novo(fixo(0)); j:comecar(); igual(j.x, P.x)
  j:correr(true); passar(j, 1.5); perto(j.x, Regras.X_CORRENDO, 2, "foi para a frente")
  j:correr(false); passar(j, 1.5); perto(j.x, P.x, 2, "voltou")
end)
teste("correndo, as pernas mexem mais rápido", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j:correr(true); passar(j, 0.5)
  j.anim = 0; passar(j, 0.11); igual(j:quadro(), 2, "troca em 0,1 s")
end)
teste("a colisão usa a posição atual do menino", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j:correr(true); passar(j, 1.5)
  j.ovos = {{x = Regras.X_CORRENDO + 5, altura = 20}}; passar(j, 0.01); igual(j.pontos, 1)
end)
teste("pausado ou na tela inicial, correr não muda nada", function()
  local j = Regras.novo(fixo(0)); j:correr(true); passar(j, 1); igual(j.x, P.x)
end)

-- Cesta: guarda cada ovo pego (com a cor); o dourado entra como dourado
teste("cesta guarda os ovos pegos com a cor", function()
  local j = Regras.novo(fixo(0)); j:comecar(); igual(#j.cesta, 0)
  j.ovos = {{x = P.x, altura = 20, tipo = "normal", cor = 3}}; passar(j, 0.01)
  igual(#j.cesta, 1); igual(j.cesta[1].cor, 3)
  j.ovos = {{x = P.x, altura = 20, tipo = "dourado"}}; passar(j, 0.01)
  igual(#j.cesta, 2); igual(j.cesta[2].tipo, "dourado")
end)
teste("recomeçar esvazia a cesta", function()
  local j = Regras.novo(fixo(0)); j:comecar(); j.cesta = {{cor = 1}}; j:comecar(); igual(#j.cesta, 0) end)

-- Medalhas pelo tempo (cada dificuldade tem seus limites)
teste("medalha de ouro, prata ou bronze pelo tempo", function()
  local L = Regras.DIFICULDADES.normal.medalhas
  igual(Regras.medalha(L.ouro - 0.1, "normal"), "ouro")
  igual(Regras.medalha(L.ouro + 0.1, "normal"), "prata")
  igual(Regras.medalha(L.prata + 0.1, "normal"), "bronze")
  assert(Regras.DIFICULDADES.facil.medalhas.ouro > L.ouro, "no fácil o ouro é mais folgado")
end)

-- Dificuldade
teste("começa no normal e troca de dificuldade só na tela inicial", function()
  local j = Regras.novo(fixo(0)); igual(j.dificuldade, "normal")
  j:mudar_dificuldade(1); igual(j.dificuldade, "dificil")
  j:mudar_dificuldade(1); igual(j.dificuldade, "dificil", "para na ponta")
  j:mudar_dificuldade(-2); igual(j.dificuldade, "facil")
  j:comecar(); j:mudar_dificuldade(1); igual(j.dificuldade, "facil", "jogando não muda")
end)
teste("fácil é mais lento e sem ovos altos; difícil é mais rápido", function()
  local f = Regras.novo(fixo(0)); f:mudar_dificuldade(-1); f:comecar()
  local n = Regras.novo(fixo(0)); n:comecar()
  local d = Regras.novo(fixo(0)); d:mudar_dificuldade(1); d:comecar()
  assert(f:velocidade() < n:velocidade() and n:velocidade() < d:velocidade(), "velocidades")
  local i = 0; local seq = {0, 0.2, 0.5, 0.5}
  local f2 = Regras.novo(function() i = i + 1; return seq[(i - 1) % 4 + 1] end); f2:mudar_dificuldade(-1); f2:comecar()
  passar(f2, Regras.DIFICULDADES.facil.intervalo + 0.01); igual(f2.ovos[1].tipo, "normal", "fácil não tem ovo alto")
end)

-- Coelho da Páscoa: passa de vez em quando e solta uma fileira de ovos
teste("coelho aparece e solta uma fileira de ovos", function()
  local j = Regras.novo(fixo(0.5)); j:comecar()
  passar(j, Regras.COELHO_PRIMEIRO - 0.05); igual(j.coelho, nil)
  local antes = #j.ovos
  local ev = passar(j, 0.1)
  assert(j.coelho, "apareceu"); assert(tem(ev, "coelho"))
  igual(#j.ovos, antes + Regras.COELHO_OVOS)
end)
teste("coelho atravessa a tela e vai embora", function()
  local j = Regras.novo(fixo(0.5)); j:comecar(); passar(j, Regras.COELHO_PRIMEIRO + 0.1)
  local x = j.coelho.x; passar(j, 0.5); assert(j.coelho.x < x, "anda para a esquerda")
  passar(j, 8); igual(j.coelho, nil)
end)

-- Hora do dia: vai de 0 (manhã) a 1 (noite) com o placar
teste("hora do dia acompanha o placar", function()
  local j = Regras.novo(fixo(0)); j:comecar(); igual(j:hora(), 0)
  j.pontos = 5; perto(j:hora(), 0.5, 0.001); j.pontos = 10; igual(j:hora(), 1)
end)

print(string.format("%d ok, %d falhas", total - falhas, falhas)); os.exit(falhas == 0 and 0 or 1)
