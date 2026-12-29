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
  igual(j:pular(), true)
  passar(j, 0.55); perto(j.altura, Regras.ALTURA_PULO, 4, "no topo")
  igual(j:pular(), false, "no ar não pula de novo")
  passar(j, 0.56); igual(j.altura, 0, "no chão"); igual(j.no_ar, false)
  igual(j:pular(), true, "no chão pula de novo")
end)

teste("primeiro ovo aparece em 1,8 s, à direita da tela, e anda para a esquerda", function()
  local j = Regras.novo(fixo(0)); j:comecar()
  passar(j, 1.7); igual(#j.ovos, 0)
  passar(j, 0.11); igual(#j.ovos, 1)
  local x = j.ovos[1].x; assert(x >= Regras.W - 5, "nasce fora da tela à direita")
  passar(j, 1); perto(j.ovos[1].x, x - Regras.VELOCIDADE, 3)
end)

teste("altura do ovo fica entre 5% e 30% do céu", function()
  local ceu = Regras.H - Regras.CHAO
  local j0 = Regras.novo(fixo(0)); j0:comecar(); passar(j0, 1.81); perto(j0.ovos[1].altura, ceu * 0.05, 1)
  local j1 = Regras.novo(fixo(0.999)); j1:comecar(); passar(j1, 1.81); perto(j1.ovos[1].altura, ceu * 0.30, 1)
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

teste("ovo alto não é pego andando, mas é pego pulando", function()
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

print(string.format("%d ok, %d falhas", total - falhas, falhas)); os.exit(falhas == 0 and 0 or 1)
