-- Páscoa do Oliver para o R36S (LÖVE 11). Desenho, sons e controles; as regras ficam em regras.lua.
local Regras = require("regras")
local controle = require("controle")
local W, H, CHAO = Regras.W, Regras.H, Regras.CHAO

local jogo, img, som, fonte = nil, {}, {}, {}
local apertados = {}           -- botões seguros agora (para SELECT + START)
local nuvens = {
  {w = 0.18, top = 0.10, dur = 35, alfa = 0.8, t = 5},
  {w = 0.12, top = 0.25, dur = 25, alfa = 0.6, t = 15},
  {w = 0.22, top = 0.15, dur = 45, alfa = 0.8, t = 0},
}
local fim_em = 0             -- quando o jogo terminou (para não pular o "Parabéns" sem querer)
local roteiro, roteiro_t, tirou_foto = {}, 0, false -- teclas simuladas para testes (PASCOA_TECLAS)

local CEU = {0.68, 0.85, 0.90}
local GRAMA, TERRA = {0x3a / 255, 0xa0 / 255, 0x3a / 255}, {0x8b / 255, 0x45 / 255, 0x13 / 255}
local VERDE = {0x4c / 255, 0xaf / 255, 0x50 / 255}

function love.load()
  love.mouse.setVisible(false)
  for _, n in ipairs({"menino-anda-1", "menino-anda-2", "menino-pula", "ovo-pascoa", "nuvem", "logo-grande", "logo-pequeno"}) do
    img[n] = love.graphics.newImage(n .. ".png", {mipmaps = true})
    img[n]:setFilter("linear", "linear"); img[n]:setMipmapFilter("linear")
  end
  som.pulo = love.audio.newSource("pulo.mp3", "static")
  som.coleta = love.audio.newSource("coleta.mp3", "static")
  fonte.pequena = love.graphics.newFont(18)
  fonte.media = love.graphics.newFont(24)
  fonte.grande = love.graphics.newFont(30)
  controle.carregar()
  jogo = Regras.novo()
  for tecla in (os.getenv("PASCOA_TECLAS") or ""):gmatch("[^,]+") do roteiro[#roteiro + 1] = tecla end
end

local function tocar(s) s:stop(); s:play() end

-- O que cada botão faz em cada tela.
local function acao(b)
  if b == "espera" then return end
  if apertados.select and apertados.start then love.event.quit(); return end
  local f = jogo.fase
  if f == "fim" and love.timer.getTime() - fim_em < 1.0 then return end
  if f == "inicio" or f == "fim" then
    if b == "a" or b == "start" or b == "b" then jogo:comecar() end
  elseif f == "pausado" then
    if b == "start" or b == "a" then jogo:pausar() end
  elseif f == "jogando" then
    if b == "start" then jogo:pausar()
    elseif (b == "a" or b == "b" or b == "up" or b == "x" or b == "y") and jogo:pular() then tocar(som.pulo) end
  end
end

local function apertar(b) if b then apertados[b] = true; acao(b) end end
local function soltar(b) if b then apertados[b] = nil end end
function love.joystickpressed(_, i) apertar(controle.botao(i)) end
function love.joystickreleased(_, i) soltar(controle.botao(i)) end
local TECLAS = {space = "a", up = "up", ["return"] = "start", escape = "select", z = "a", x = "b"}
function love.keypressed(k) if k == "escape" then love.event.quit() end apertar(TECLAS[k]) end
function love.keyreleased(k) soltar(TECLAS[k]) end

function love.update(dt)
  dt = math.min(dt, 0.1) -- uma travada não faz os ovos "pularem"
  if jogo.fase ~= "pausado" then
    for _, n in ipairs(nuvens) do n.t = (n.t + dt) % n.dur end
  end
  for _, e in ipairs(jogo:atualizar(dt)) do
    if e == "coletou" then tocar(som.coleta) end
    if e == "venceu" then fim_em = love.timer.getTime() end
  end
  if #roteiro > 0 or os.getenv("PASCOA_SHOT") then
    roteiro_t = roteiro_t + dt
    if #roteiro > 0 and roteiro_t > 0.6 then
      roteiro_t = 0; local b = table.remove(roteiro, 1); apertados[b] = true; acao(b); apertados[b] = nil
    elseif #roteiro == 0 and os.getenv("PASCOA_SHOT") and roteiro_t > 1.0 and not tirou_foto then
      tirou_foto = true
      love.graphics.captureScreenshot(function(i)
        local f = io.open(os.getenv("PASCOA_SHOT"), "wb"); f:write(i:encode("png"):getString()); f:close()
        love.event.quit()
      end)
    end
  end
end

-- Desenha a imagem inteira dentro da caixa (como background-size: contain), apoiada embaixo.
local function caber(im, x, y, w, h, alfa)
  local s = math.min(w / im:getWidth(), h / im:getHeight())
  love.graphics.setColor(1, 1, 1, alfa or 1)
  love.graphics.draw(im, x + (w - im:getWidth() * s) / 2, y + h - im:getHeight() * s, 0, s, s)
end

local function texto_sombra(t, x, y, f, alinhar, largura)
  love.graphics.setFont(f)
  love.graphics.setColor(1, 1, 1, 0.9)
  love.graphics.printf(t, x + 1, y + 1, largura or W, alinhar or "left")
  love.graphics.setColor(0, 0, 0)
  love.graphics.printf(t, x, y, largura or W, alinhar or "left")
end

local function botao(rotulo, cy)
  love.graphics.setFont(fonte.media)
  local w = fonte.media:getWidth(rotulo) + 90
  local x = (W - w) / 2
  love.graphics.setColor(VERDE)
  love.graphics.rectangle("fill", x, cy, w, 48, 8, 8)
  love.graphics.setColor(1, 1, 1)
  love.graphics.circle("line", x + 30, cy + 24, 14)
  love.graphics.printf("A", x + 16, cy + 24 - fonte.media:getHeight() / 2, 28, "center")
  love.graphics.print(rotulo, x + 56, cy + 24 - fonte.media:getHeight() / 2)
end

local function camada(alfa)
  love.graphics.setColor(0, 0, 0, alfa or 0.7)
  love.graphics.rectangle("fill", 0, 0, W, H)
end

local function chao_y(altura, h) return H - CHAO - altura - h end

function love.draw()
  love.graphics.clear(CEU)
  -- nuvens: entram pela direita e saem pela esquerda, sem parar
  for _, n in ipairs(nuvens) do
    local w = W * n.w
    local x = W - (n.t / n.dur) * (W + W * 0.25)
    caber(img.nuvem, x, H * n.top, w, w * 0.56, n.alfa)
  end
  -- chão: grama em cima, terra embaixo
  love.graphics.setColor(GRAMA); love.graphics.rectangle("fill", 0, H - CHAO, W, CHAO * 0.3)
  love.graphics.setColor(TERRA); love.graphics.rectangle("fill", 0, H - CHAO * 0.7, W, CHAO * 0.7)

  local O, P = Regras.OVO, Regras.PERSONAGEM
  for _, o in ipairs(jogo.ovos) do caber(img["ovo-pascoa"], o.x, chao_y(o.altura, O.h), O.w, O.h) end
  local q = jogo:quadro()
  local menino = q == "pulo" and img["menino-pula"] or img["menino-anda-" .. q]
  if jogo.fase == "inicio" then menino = img["menino-anda-1"] end
  caber(menino, P.x, chao_y(jogo.altura, P.h), P.w, P.h)

  local f = jogo.fase
  if f == "jogando" or f == "pausado" then
    caber(img["logo-pequeno"], (W - 90) / 2, 8, 90, 50)
    texto_sombra("Ovos: " .. jogo.pontos, 18, 14, fonte.media)
    texto_sombra(string.format("Tempo: %.1fs", jogo.tempo), 0, 14, fonte.media, "right", W - 18)
  end
  if f == "inicio" then
    camada()
    caber(img["logo-grande"], W * 0.15, 30, W * 0.7, 250)
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf("Pegue 10 Ovos de Páscoa!", 0, 300, W, "center")
    love.graphics.setFont(fonte.pequena); love.graphics.setColor(1, 1, 1, 0.85)
    love.graphics.printf("Aperte A para pular", 0, 344, W, "center")
    botao("Iniciar Jogo", 390)
  elseif f == "fim" then
    camada()
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf(string.format("Parabéns!\nVocê pegou %d ovos em %.1fs!", Regras.META, jogo.tempo_final),
                         30, 150, W - 60, "center")
    botao("Jogar Novamente", 290)
  elseif f == "pausado" then
    camada(0.55)
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf("Pausado", 0, 180, W, "center")
    love.graphics.setFont(fonte.pequena)
    love.graphics.printf("START continua      SELECT + START sai", 0, 240, W, "center")
  end
end
