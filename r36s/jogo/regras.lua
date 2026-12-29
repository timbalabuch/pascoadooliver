-- Regras do Páscoa do Oliver (sem desenho, sem LÖVE): pulo, ovos, pontos, tempo e fim.
-- Valores tirados da versão web (script.js e style.css), ajustados para a tela 640x480.
local Regras = {}
Regras.__index = Regras

Regras.W, Regras.H = 640, 480
Regras.CHAO = 50                          -- altura do chão (grama + terra)
Regras.PERSONAGEM = {x = 40, w = 50, h = 108}
Regras.OVO = {w = 38, h = 48}
Regras.VELOCIDADE = 220                   -- px/s dos ovos para a esquerda
Regras.INTERVALO = 1.8                    -- s entre tentativas de criar ovo
Regras.ESPACO_MIN = 0.30                  -- distância mínima entre ovos (fração da largura)
Regras.ALTURA_PULO = 190                  -- pulo simples: sobe 190 px e volta em 1,1 s
Regras.DURACAO_PULO = 1.1
Regras.EXTRA_DUPLO = 120                  -- o pulo duplo sobe mais 120 px a partir de onde está
Regras.GRAVIDADE = 8 * Regras.ALTURA_PULO / Regras.DURACAO_PULO ^ 2
Regras.IMPULSO = 4 * Regras.ALTURA_PULO / Regras.DURACAO_PULO
Regras.IMPULSO_DUPLO = math.sqrt(2 * Regras.GRAVIDADE * Regras.EXTRA_DUPLO)
-- Alturas dos ovos (px acima do chão): todos acima da cabeça (ninguém pega só andando).
Regras.OVO_NORMAL = {115, 280}            -- alcança com o pulo simples
Regras.OVO_ALTO = {300, 330}              -- só com o pulo duplo
Regras.CHANCE_DOURADO, Regras.CHANCE_ALTO = 0.10, 0.25
Regras.VALOR_DOURADO = 3
Regras.ACELERA = 0.04                     -- +4% de velocidade a cada ovo
Regras.META = 10
Regras.MARGEM = 5                         -- folga na colisão
Regras.PASSO_ANDAR = 0.2                  -- s por quadro da caminhada

function Regras.novo(aleatorio)
  local j = setmetatable({aleatorio = aleatorio or math.random}, Regras)
  j.fase = "inicio"
  j:zerar()
  return j
end

function Regras:zerar()
  self.pontos, self.tempo, self.tempo_final = 0, 0, nil
  self.ovos = {}
  self.altura, self.vy, self.no_ar, self.duplo_usado = 0, 0, false, false
  self.prox_ovo = Regras.INTERVALO
  self.anim = 0
end

function Regras:comecar()
  self:zerar()
  self.fase = "jogando"
end

function Regras:pausar()
  if self.fase == "jogando" then self.fase = "pausado"
  elseif self.fase == "pausado" then self.fase = "jogando" end
end

-- Devolve "pulo", "duplo" (no ar, uma vez por pulo) ou false.
function Regras:pular()
  if self.fase ~= "jogando" then return false end
  if not self.no_ar then
    self.no_ar, self.duplo_usado, self.vy = true, false, Regras.IMPULSO
    return "pulo"
  elseif not self.duplo_usado then
    self.duplo_usado, self.vy = true, Regras.IMPULSO_DUPLO
    return "duplo"
  end
  return false
end

-- Altura mais alta possível: pulo duplo no topo do simples.
function Regras.altura_maxima() return Regras.ALTURA_PULO + Regras.EXTRA_DUPLO end

function Regras:velocidade() return Regras.VELOCIDADE * (1 + Regras.ACELERA * self.pontos) end

-- Menor tempo é o recorde. Devolve o recorde novo e se foi batido.
function Regras.recorde(anterior, tempo)
  if not anterior or tempo < anterior then return tempo, true end
  return anterior, false
end

-- 1 ou 2 andando, "pulo" no ar.
function Regras:quadro()
  if self.no_ar then return "pulo" end
  return math.floor(self.anim / Regras.PASSO_ANDAR) % 2 + 1
end

local function encosta(ax, ab, aw, ah, bx, bb, bw, bh)
  local m = Regras.MARGEM
  return ax < bx + bw - m and ax + aw > bx + m and ab < bb + bh - m and ab + ah > bb + m
end

function Regras:criar_ovo()
  local ultimo = self.ovos[#self.ovos]
  if ultimo and ultimo.x > Regras.W - Regras.W * Regras.ESPACO_MIN then return end
  local x = Regras.W + self.aleatorio() * Regras.W * 0.1
  local r = self.aleatorio()
  local tipo = r < Regras.CHANCE_DOURADO and "dourado" or r < Regras.CHANCE_DOURADO + Regras.CHANCE_ALTO and "alto" or "normal"
  local faixa = tipo == "alto" and Regras.OVO_ALTO or Regras.OVO_NORMAL
  self.ovos[#self.ovos + 1] = {x = x, tipo = tipo, altura = faixa[1] + self.aleatorio() * (faixa[2] - faixa[1])}
end

-- Avança o jogo; devolve a lista de acontecimentos ("coletou", "venceu").
function Regras:atualizar(dt)
  local ev = {}
  if self.fase ~= "jogando" then return ev end
  self.tempo = self.tempo + dt

  if self.no_ar then
    -- gravidade constante (conta exata, não depende do tamanho do passo)
    self.altura = self.altura + self.vy * dt - Regras.GRAVIDADE * dt * dt / 2
    self.vy = self.vy - Regras.GRAVIDADE * dt
    if self.altura <= 0 then
      self.no_ar, self.altura, self.vy, self.anim = false, 0, 0, 0
      ev[#ev + 1] = "pousou"
    end
  else
    self.anim = self.anim + dt
  end

  self.prox_ovo = self.prox_ovo - dt
  if self.prox_ovo <= 0 then
    self.prox_ovo = self.prox_ovo + Regras.INTERVALO
    self:criar_ovo()
  end

  local P, O = Regras.PERSONAGEM, Regras.OVO
  for i = #self.ovos, 1, -1 do
    local o = self.ovos[i]
    o.x = o.x - self:velocidade() * dt
    if encosta(P.x, self.altura, P.w, P.h, o.x, o.altura, O.w, O.h) then
      table.remove(self.ovos, i)
      local dourado = o.tipo == "dourado"
      self.pontos = math.min(Regras.META, self.pontos + (dourado and Regras.VALOR_DOURADO or 1))
      ev[#ev + 1] = dourado and "dourado" or "coletou"
      self.ultimo = o -- onde foi pego (para as estrelinhas)
      if self.pontos >= Regras.META then
        self.fase, self.tempo_final = "fim", self.tempo
        ev[#ev + 1] = "venceu"
        return ev
      end
    elseif o.x < -O.w then
      table.remove(self.ovos, i)
    end
  end
  return ev
end

return Regras
