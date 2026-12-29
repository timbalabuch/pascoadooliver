-- Testes dos efeitos (partículas), sem LÖVE: lua tests/efeitos_spec.lua
package.path = "jogo/?.lua;" .. package.path
local Efeitos = require("efeitos")
local falhas, total = 0, 0
local function teste(nome, f)
  total = total + 1
  local ok, err = pcall(f)
  if not ok then falhas = falhas + 1; print("FALHOU: " .. nome .. "\n  " .. tostring(err)) end
end
local function igual(a, b, msg) if a ~= b then error((msg or "") .. " esperado " .. tostring(b) .. ", veio " .. tostring(a), 2) end end
local function passar(e, seg) for _ = 1, math.floor(seg * 100 + 0.5) do e:atualizar(0.01) end end
local function meio() return 0.5 end
local function conta(e, tipo) local n = 0 for _, p in ipairs(e.p) do if p.tipo == tipo then n = n + 1 end end return n end

teste("estrelinhas saem do ovo e somem", function()
  local e = Efeitos.novo(meio); e:estrelas(100, 200, {1, 1, 0}, 8)
  igual(conta(e, "estrela"), 8); passar(e, 1); igual(#e.p, 0)
end)
teste("+1 sobe e some", function()
  local e = Efeitos.novo(meio); e:texto(100, 200, "+1")
  passar(e, 0.3); assert(e.p[1].y < 200, "subiu"); igual(e.p[1].texto, "+1"); passar(e, 1); igual(#e.p, 0)
end)
teste("poeira dos dois lados do pé", function()
  local e = Efeitos.novo(function() return 0 end); e:poeira(60, 430)
  local esq, dir = 0, 0
  for _, p in ipairs(e.p) do if p.vx < 0 then esq = esq + 1 elseif p.vx > 0 then dir = dir + 1 end end
  assert(esq > 0 and dir > 0, "esq " .. esq .. " dir " .. dir); passar(e, 1); igual(#e.p, 0)
end)
teste("confete cai do alto da tela", function()
  local e = Efeitos.novo(meio); e:confete(640, 60)
  igual(conta(e, "confete"), 60); local y = e.p[1].y; assert(y <= 0, "começa acima da tela")
  passar(e, 1); assert(e.p[1].y > y + 50, "caiu"); passar(e, 6); igual(#e.p, 0)
end)
teste("transparência vai de 1 a 0 com a vida", function()
  local e = Efeitos.novo(meio); e:texto(0, 0, "+3"); igual(Efeitos.alfa(e.p[1]), 1)
  passar(e, 0.45); local a = Efeitos.alfa(e.p[1]); assert(a > 0 and a < 1, "metade: " .. a)
end)
teste("limpar tira tudo", function()
  local e = Efeitos.novo(meio); e:confete(640, 10); e:limpar(); igual(#e.p, 0) end)

print(string.format("%d ok, %d falhas", total - falhas, falhas)); os.exit(falhas == 0 and 0 or 1)
