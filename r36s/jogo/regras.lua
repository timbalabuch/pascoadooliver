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
Regras.CORES = {"original", "rosa", "azul", "verde", "roxo"} -- cores dos ovos comuns
Regras.ESCALA_DOURADO = 1.4               -- o dourado é maior (e mais fácil de pegar)
-- Correr: segurando a seta para a frente, tudo anda mais rápido e o menino avança na tela.
Regras.FATOR_CORRIDA = 1.6
Regras.X_CORRENDO = 130
Regras.PASSO_CORRENDO = 0.1               -- s por quadro da caminhada, correndo
-- Dificuldades: velocidade, chance de ovo alto, aceleração por ovo, intervalo entre ovos
-- e limites de tempo (s) para medalha de ouro e de prata.
Regras.ORDEM_DIFICULDADE = {"facil", "normal", "dificil"}
Regras.DIFICULDADES = {
  facil = {nome = "Fácil", vel = 0.8, alto = 0, acelera = 0.03, intervalo = 1.6, medalhas = {ouro = 24, prata = 34}},
  normal = {nome = "Normal", vel = 1, alto = 0.25, acelera = 0.04, intervalo = 1.8, medalhas = {ouro = 18, prata = 26}},
  dificil = {nome = "Difícil", vel = 1.2, alto = 0.45, acelera = 0.06, intervalo = 1.5, medalhas = {ouro = 16, prata = 23}},
}
-- Coelho da Páscoa: aparece aos 10 s e depois a cada 20 s, soltando uma fileira de ovos.
Regras.COELHO_PRIMEIRO, Regras.COELHO_INTERVALO, Regras.COELHO_OVOS = 10, 20, 4
Regras.META = 10
Regras.MARGEM = 5                         -- folga na colisão
Regras.PASSO_ANDAR = 0.2                  -- s por quadro da caminhada

function Regras.novo(aleatorio)
  local j = setmetatable({aleatorio = aleatorio or math.random}, Regras)
  j.fase, j.dificuldade = "inicio", "normal"
  j:zerar()
  return j
end

function Regras:zerar()
  self.pontos, self.tempo, self.tempo_final = 0, 0, nil
  self.ovos = {}
  self.altura, self.vy, self.no_ar, self.duplo_usado = 0, 0, false, false
  self.prox_ovo = Regras.DIFICULDADES[self.dificuldade].intervalo
  self.cesta = {}
  self.coelho, self.prox_coelho = nil, Regras.COELHO_PRIMEIRO
  self.anim = 0
  self.x, self.correndo, self.fator = Regras.PERSONAGEM.x, false, 1
end

function Regras:correr(sim) self.correndo = sim and true or false end

function Regras:dif() return Regras.DIFICULDADES[self.dificuldade] end

-- Troca a dificuldade (-1 / +1), só na tela inicial ou na final.
function Regras:mudar_dificuldade(d)
  if self.fase ~= "inicio" and self.fase ~= "fim" then return end
  local ordem, i = Regras.ORDEM_DIFICULDADE, 1
  for k, nome in ipairs(ordem) do if nome == self.dificuldade then i = k end end
  self.dificuldade = ordem[math.max(1, math.min(#ordem, i + d))]
end

-- "ouro", "prata" ou "bronze" pelo tempo da partida.
function Regras.medalha(tempo, dificuldade)
  local m = Regras.DIFICULDADES[dificuldade or "normal"].medalhas
  if tempo <= m.ouro then return "ouro" elseif tempo <= m.prata then return "prata" end
  return "bronze"
end

-- Hora do dia: 0 de manhã, 1 de noite (anda com o placar).
function Regras:hora() return self.pontos / Regras.META end

-- Largura e altura do ovo na tela (o dourado é maior; cresce a partir do centro).
function Regras.tamanho_ovo(o)
  if o.tipo == "dourado" then return Regras.OVO.w * Regras.ESCALA_DOURADO, Regras.OVO.h * Regras.ESCALA_DOURADO end
  return Regras.OVO.w, Regras.OVO.h
end

-- Caixa do ovo: x da esquerda, altura de baixo, largura e altura.
function Regras.caixa_ovo(o)
  local w, h = Regras.tamanho_ovo(o)
  return o.x - (w - Regras.OVO.w) / 2, o.altura - (h - Regras.OVO.h) / 2, w, h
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

function Regras:velocidade()
  local d = self:dif()
  return Regras.VELOCIDADE * d.vel * (1 + d.acelera * self.pontos) * self.fator
end

-- Menor tempo é o recorde. Devolve o recorde novo e se foi batido.
function Regras.recorde(anterior, tempo)
  if not anterior or tempo < anterior then return tempo, true end
  return anterior, false
end

-- 1 ou 2 andando, "pulo" no ar.
function Regras:quadro()
  if self.no_ar then return "pulo" end
  local passo = self.correndo and Regras.PASSO_CORRENDO or Regras.PASSO_ANDAR
  return math.floor(self.anim / passo) % 2 + 1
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
  local tipo = r < Regras.CHANCE_DOURADO and "dourado" or r < Regras.CHANCE_DOURADO + self:dif().alto and "alto" or "normal"
  local faixa = tipo == "alto" and Regras.OVO_ALTO or Regras.OVO_NORMAL
  local ovo = {x = x, tipo = tipo, altura = faixa[1] + self.aleatorio() * (faixa[2] - faixa[1])}
  if tipo ~= "dourado" then ovo.cor = math.min(#Regras.CORES, math.floor(self.aleatorio() * #Regras.CORES) + 1) end
  self.ovos[#self.ovos + 1] = ovo
end

-- Avança o jogo; devolve a lista de acontecimentos ("coletou", "venceu").
function Regras:atualizar(dt)
  local ev = {}
  if self.fase ~= "jogando" then return ev end
  self.tempo = self.tempo + dt
  -- correr: velocidade e posição chegam aos poucos no alvo (sem tranco)
  local alvo_f = self.correndo and Regras.FATOR_CORRIDA or 1
  local alvo_x = self.correndo and Regras.X_CORRENDO or Regras.PERSONAGEM.x
  self.fator = alvo_f + (self.fator - alvo_f) * math.exp(-6 * dt)
  self.x = alvo_x + (self.x - alvo_x) * math.exp(-4 * dt)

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
    self.prox_ovo = self.prox_ovo + self:dif().intervalo
    self:criar_ovo()
  end

  -- coelho da Páscoa
  self.prox_coelho = self.prox_coelho - dt
  if self.prox_coelho <= 0 then
    self.prox_coelho = self.prox_coelho + Regras.COELHO_INTERVALO
    self.coelho = {x = Regras.W + 40, t = 0}
    local n = Regras.COELHO_OVOS
    for k = 0, n - 1 do -- fileira em arco, logo atrás do coelho
      self.ovos[#self.ovos + 1] = {x = Regras.W + 110 + k * 70, tipo = "normal",
        altura = 135 + math.sin(k / (n - 1) * math.pi) * 70,
        cor = math.min(#Regras.CORES, math.floor(self.aleatorio() * #Regras.CORES) + 1)}
    end
    ev[#ev + 1] = "coelho"
  end
  if self.coelho then
    self.coelho.t = self.coelho.t + dt
    self.coelho.x = self.coelho.x - self:velocidade() * 1.5 * dt
    if self.coelho.x < -100 then self.coelho = nil end
  end

  local P, O = Regras.PERSONAGEM, Regras.OVO
  for i = #self.ovos, 1, -1 do
    local o = self.ovos[i]
    o.x = o.x - self:velocidade() * dt
    local ox, ob, ow, oh = Regras.caixa_ovo(o)
    if encosta(self.x, self.altura, P.w, P.h, ox, ob, ow, oh) then
      table.remove(self.ovos, i)
      local dourado = o.tipo == "dourado"
      self.cesta[#self.cesta + 1] = {tipo = o.tipo, cor = o.cor}
      self.pontos = math.min(Regras.META, self.pontos + (dourado and Regras.VALOR_DOURADO or 1))
      ev[#ev + 1] = dourado and "dourado" or "coletou"
      self.ultimo = o -- onde foi pego (para as estrelinhas)
      if self.pontos >= Regras.META then
        self.fase, self.tempo_final = "fim", self.tempo
        ev[#ev + 1] = "venceu"
        return ev
      end
    elseif ox + ow < 0 then
      table.remove(self.ovos, i)
    end
  end
  return ev
end

return Regras
