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
Regras.ALTURA_MIN, Regras.ALTURA_MAX = 0.05, 0.30 -- altura do ovo (fração do céu)
Regras.ALTURA_PULO = 190
Regras.DURACAO_PULO = 1.1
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
  self.altura, self.no_ar, self.t_pulo = 0, false, 0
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

function Regras:pular()
  if self.fase ~= "jogando" or self.no_ar then return false end
  self.no_ar, self.t_pulo = true, 0
  return true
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
  local ceu = Regras.H - Regras.CHAO
  local min, max = ceu * Regras.ALTURA_MIN, ceu * Regras.ALTURA_MAX
  self.ovos[#self.ovos + 1] = {
    x = Regras.W + self.aleatorio() * Regras.W * 0.1,
    altura = min + self.aleatorio() * (max - min),
  }
end

-- Avança o jogo; devolve a lista de acontecimentos ("coletou", "venceu").
function Regras:atualizar(dt)
  local ev = {}
  if self.fase ~= "jogando" then return ev end
  self.tempo = self.tempo + dt

  if self.no_ar then
    self.t_pulo = self.t_pulo + dt
    local f = self.t_pulo / Regras.DURACAO_PULO
    if f >= 1 then
      self.no_ar, self.altura, self.anim = false, 0, 0
    else
      self.altura = 4 * Regras.ALTURA_PULO * f * (1 - f)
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
    o.x = o.x - Regras.VELOCIDADE * dt
    if encosta(P.x, self.altura, P.w, P.h, o.x, o.altura, O.w, O.h) then
      table.remove(self.ovos, i)
      self.pontos = self.pontos + 1
      ev[#ev + 1] = "coletou"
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
