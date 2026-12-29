-- O compilador do LuaJIT tem defeitos no ARM64 do R36S: com ele ligado, o jogo quebrava
-- ("Segmentation fault") em 2 de cada 3 partidas longas, dentro de código Lua puro.
-- Desligado, 6 de 6 partidas passaram. O jogo é leve e continua a 60 quadros por segundo.
if jit then jit.off() end

-- Páscoa do Oliver para o R36S (LÖVE 11). Desenho, sons e controles.
-- As regras ficam em regras.lua e os efeitos (partículas) em efeitos.lua.
local Regras = require("regras")
local Efeitos = require("efeitos")
local controle = require("controle")
local W, H, CHAO = Regras.W, Regras.H, Regras.CHAO
local CHAO_Y = H - CHAO

local jogo, fx, img, som, fonte = nil, nil, {}, {}, {}
local apertados = {}          -- botões seguros agora (para SELECT + START)
local t = 0                   -- relógio da tela (animações)
local rolagem = 0             -- quanto o cenário já andou (px)
local pulso = 0               -- placar "pula" ao pegar ovo
local poeira_t = 0            -- poeirinha enquanto corre
local fim_em = 0              -- quando terminou (para não pular o "Parabéns" sem querer)
local recorde, bateu = nil, false
local nuvens = {
  {w = 0.18, top = 0.10, dur = 35, alfa = 0.8, t = 5},
  {w = 0.12, top = 0.25, dur = 25, alfa = 0.6, t = 15},
  {w = 0.22, top = 0.15, dur = 45, alfa = 0.8, t = 0},
}
local roteiro, roteiro_t, tirou_foto = {}, 0, false -- teclas simuladas para testes (PASCOA_TECLAS)

local CEU_ALTO, CEU_BAIXO = {0.55, 0.78, 0.93}, {0.75, 0.89, 0.95}
local GRAMA, GRAMA_ESCURA = {0x3a / 255, 0xa0 / 255, 0x3a / 255}, {0.16, 0.5, 0.18}
local TERRA, TERRA_ESCURA = {0x8b / 255, 0x45 / 255, 0x13 / 255}, {0.45, 0.22, 0.07}
local VERDE = {0x4c / 255, 0xaf / 255, 0x50 / 255}
local OURO = {1, 0.82, 0.2}

local function ler_recorde()
  local s = love.filesystem.read("recorde.txt")
  return s and tonumber(s) or nil
end

-- Muda a cor do ovo girando o matiz (mantém desenho e brilho). Feito uma vez, ao abrir.
local MATIZ = {original = {0, 1, 1}, rosa = {0.85, 1.15, 1.35}, azul = {0.52, 1.1, 1.4},
               verde = {0.24, 1.1, 1.3}, roxo = {0.7, 1.0, 1.35}} -- giro, saturação, brilho
local SHADER_MATIZ = [[
extern number giro; extern number sat; extern number brilho;
vec3 hsv(vec3 c) {
  vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
  vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
  vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
  float d = q.x - min(q.w, q.y);
  return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1.0e-10)), d / (q.x + 1.0e-10), q.x);
}
vec3 rgb(vec3 c) {
  vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
  return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
vec4 effect(vec4 cor, Image tex, vec2 tc, vec2 sc) {
  vec4 t = Texel(tex, tc);
  vec3 h = hsv(t.rgb);
  h.x = fract(h.x + giro); h.y = clamp(h.y * sat, 0.0, 1.0); h.z = clamp(h.z * brilho, 0.0, 1.0);
  return vec4(rgb(h), t.a) * cor;
}]]
local function pintar_ovos()
  local base = img["ovo-pascoa"]
  local sh = love.graphics.newShader(SHADER_MATIZ)
  local prontos = {}
  for i, nome in ipairs(Regras.CORES) do
    local m = MATIZ[nome]
    local c = love.graphics.newCanvas(base:getWidth(), base:getHeight(), {mipmaps = "auto"})
    c:setFilter("linear", "linear"); c:setMipmapFilter("linear")
    love.graphics.setCanvas(c); love.graphics.clear(0, 0, 0, 0)
    sh:send("giro", m[1]); sh:send("sat", m[2]); sh:send("brilho", m[3])
    love.graphics.setShader(sh); love.graphics.setColor(1, 1, 1); love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(base, 0, 0)
    love.graphics.setShader(); love.graphics.setBlendMode("alpha"); love.graphics.setCanvas()
    prontos[i] = c
  end
  return prontos
end

function love.load()
  love.mouse.setVisible(false)
  for _, n in ipairs({"menino-anda-1", "menino-anda-2", "menino-pula", "ovo-pascoa", "nuvem", "logo-grande", "logo-pequeno"}) do
    img[n] = love.graphics.newImage(n .. ".png", {mipmaps = true})
    img[n]:setFilter("linear", "linear"); img[n]:setMipmapFilter("linear")
  end
  som.pulo = love.audio.newSource("pulo.mp3", "static")
  som.duplo = som.pulo:clone(); som.duplo:setPitch(1.35)
  som.coleta = love.audio.newSource("coleta.mp3", "static")
  som.dourado = som.coleta:clone(); som.dourado:setPitch(1.3)
  fonte.pequena = love.graphics.newFont(18)
  fonte.media = love.graphics.newFont(24)
  fonte.grande = love.graphics.newFont(30)
  -- céu em degradê
  img.ceu = love.graphics.newMesh({
    {0, 0, 0, 0, CEU_ALTO[1], CEU_ALTO[2], CEU_ALTO[3], 1}, {W, 0, 0, 0, CEU_ALTO[1], CEU_ALTO[2], CEU_ALTO[3], 1},
    {W, CHAO_Y, 0, 0, CEU_BAIXO[1], CEU_BAIXO[2], CEU_BAIXO[3], 1}, {0, CHAO_Y, 0, 0, CEU_BAIXO[1], CEU_BAIXO[2], CEU_BAIXO[3], 1},
  }, "fan", "static")
  img.ovos = pintar_ovos()
  controle.carregar()
  jogo, fx = Regras.novo(), Efeitos.novo()
  recorde = ler_recorde()
  for tecla in (os.getenv("PASCOA_TECLAS") or ""):gmatch("[^,]+") do roteiro[#roteiro + 1] = tecla end
end

local function tocar(s) s:stop(); s:play() end

local P = Regras.PERSONAGEM
local function pe_x() return jogo.x + P.w / 2 end

local function comecar() jogo:comecar(); fx:limpar(); bateu = false end

-- O que cada botão faz em cada tela.
local function acao(b)
  if b == "espera" then return end
  if apertados.select and apertados.start then love.event.quit(); return end
  local f = jogo.fase
  if f == "fim" and love.timer.getTime() - fim_em < 1.0 then return end
  if f == "inicio" or f == "fim" then
    if b == "a" or b == "start" or b == "b" then comecar() end
  elseif f == "pausado" then
    if b == "start" or b == "a" then jogo:pausar() end
  elseif f == "jogando" then
    if b == "start" then jogo:pausar()
    elseif b == "a" or b == "b" or b == "up" or b == "x" or b == "y" then
      local r = jogo:pular()
      if r == "pulo" then tocar(som.pulo)
      elseif r == "duplo" then
        tocar(som.duplo)
        fx:estrelas(pe_x(), CHAO_Y - jogo.altura, {1, 1, 1}, 6)
      end
    end
  end
end

local function apertar(b) if b then apertados[b] = true; acao(b) end end
local function soltar(b) if b then apertados[b] = nil end end
function love.joystickpressed(_, i) apertar(controle.botao(i)) end
function love.joystickreleased(_, i) soltar(controle.botao(i)) end
local TECLAS = {space = "a", up = "up", right = "right", ["return"] = "start", escape = "select", z = "a", x = "b"}
function love.keypressed(k) if k == "escape" then love.event.quit() end apertar(TECLAS[k]) end
function love.keyreleased(k) soltar(TECLAS[k]) end

local function venceu()
  fim_em = love.timer.getTime()
  recorde, bateu = Regras.recorde(recorde, jogo.tempo_final)
  if bateu then love.filesystem.write("recorde.txt", string.format("%.2f", recorde)) end
  fx:confete(W, 90)
end

function love.update(dt)
  dt = math.min(dt, 0.1) -- uma travada não faz os ovos "pularem"
  t = t + dt
  local f = jogo.fase
  if f ~= "pausado" then
    for _, n in ipairs(nuvens) do n.t = (n.t + dt) % n.dur end
    fx:atualizar(dt)
  end
  jogo:correr(f == "jogando" and apertados.right)
  if f == "jogando" and jogo.correndo and not jogo.no_ar then
    poeira_t = (poeira_t or 0) + dt
    if poeira_t > 0.15 then poeira_t = 0; fx:poeira(jogo.x + 8, CHAO_Y) end
  end
  if f == "jogando" then rolagem = rolagem + jogo:velocidade() * dt
  elseif f == "inicio" then rolagem = rolagem + 60 * dt end
  pulso = math.max(0, pulso - dt * 3)
  for _, e in ipairs(jogo:atualizar(dt)) do
    local o = jogo.ultimo
    if e == "coletou" or e == "dourado" then
      local ox, oy = o.x + Regras.OVO.w / 2, CHAO_Y - o.altura - Regras.OVO.h / 2
      local dourado = e == "dourado"
      tocar(dourado and som.dourado or som.coleta)
      fx:estrelas(ox, oy, dourado and OURO or {1, 1, 0.75}, dourado and 14 or 8)
      fx:texto(ox - 20, oy - 30, dourado and "+3" or "+1", dourado and OURO or {1, 1, 1})
      pulso = 1
    elseif e == "pousou" then fx:poeira(pe_x(), CHAO_Y)
    elseif e == "venceu" then venceu() end
  end
  -- só para testes no console: termina a partida sozinha com o tempo pedido
  local teste_fim = tonumber(os.getenv("PASCOA_TESTE_FIM") or "")
  if teste_fim and jogo.fase == "jogando" and jogo.tempo > 0.5 then
    jogo.pontos, jogo.fase, jogo.tempo_final = Regras.META, "fim", teste_fim
    venceu()
  end
  -- na vitória o confete continua caindo de pouco em pouco
  if jogo.fase == "fim" and #fx.p < 60 then fx:confete(W, 2) end

  if #roteiro > 0 or os.getenv("PASCOA_SHOT") then
    roteiro_t = roteiro_t + dt
    if #roteiro > 0 and roteiro_t > 0.6 then
      roteiro_t = 0; local b = table.remove(roteiro, 1); apertados[b] = true; acao(b); apertados[b] = nil
    elseif #roteiro == 0 and os.getenv("PASCOA_SHOT") and roteiro_t > 1.0 and not tirou_foto then
      tirou_foto = true
      love.graphics.captureScreenshot(function(i)
        local fh = io.open(os.getenv("PASCOA_SHOT"), "wb"); fh:write(i:encode("png"):getString()); fh:close()
        love.event.quit()
      end)
    end
  end
end

-- Desenha a imagem inteira dentro da caixa (como background-size: contain), apoiada embaixo.
local function caber(im, x, y, w, h, alfa, cor)
  local s = math.min(w / im:getWidth(), h / im:getHeight())
  cor = cor or {1, 1, 1}
  love.graphics.setColor(cor[1], cor[2], cor[3], alfa or 1)
  love.graphics.draw(im, x + (w - im:getWidth() * s) / 2, y + h - im:getHeight() * s, 0, s, s)
end

local function estrela(x, y, r, rot)
  local pts = {}
  for k = 0, 7 do
    local raio = (k % 2 == 0) and r or r * 0.4
    local a = rot + k * math.pi / 4
    pts[#pts + 1] = x + math.cos(a) * raio; pts[#pts + 1] = y + math.sin(a) * raio
  end
  love.graphics.polygon("fill", pts)
end

-- Repete um desenho ao longo da tela, andando com o cenário numa velocidade própria.
local function faixa(espaco, fator, desenhar)
  local desloc = (rolagem * fator) % espaco
  for x = -espaco, W + espaco, espaco do desenhar(x - desloc) end
end

local function cenario()
  love.graphics.setColor(1, 1, 1); love.graphics.draw(img.ceu)
  for _, n in ipairs(nuvens) do
    local w = W * n.w
    caber(img.nuvem, W - (n.t / n.dur) * (W * 1.25), H * n.top, w, w * 0.56, n.alfa)
  end
  -- morros ao longe (bem devagar)
  faixa(420, 0.15, function(x)
    love.graphics.setColor(0.56, 0.8, 0.56); love.graphics.ellipse("fill", x + 120, CHAO_Y + 40, 230, 130)
    love.graphics.setColor(0.5, 0.75, 0.5); love.graphics.ellipse("fill", x + 330, CHAO_Y + 50, 170, 105)
  end)
  -- árvores e arbustos (meia velocidade)
  faixa(300, 0.5, function(x)
    love.graphics.setColor(0.5, 0.33, 0.18); love.graphics.rectangle("fill", x + 52, CHAO_Y - 70, 14, 70)
    love.graphics.setColor(0.27, 0.62, 0.27); love.graphics.circle("fill", x + 59, CHAO_Y - 88, 34)
    love.graphics.setColor(0.33, 0.7, 0.32); love.graphics.circle("fill", x + 44, CHAO_Y - 76, 22)
    love.graphics.circle("fill", x + 76, CHAO_Y - 78, 20)
    love.graphics.setColor(0.3, 0.66, 0.3); love.graphics.ellipse("fill", x + 200, CHAO_Y - 8, 34, 18)
    love.graphics.setColor(1, 0.55, 0.7); love.graphics.circle("fill", x + 190, CHAO_Y - 16, 4)
    love.graphics.setColor(1, 0.9, 0.3); love.graphics.circle("fill", x + 212, CHAO_Y - 12, 4)
  end)
  -- chão: grama em cima, terra embaixo, com tufos e pedrinhas andando junto com os ovos
  love.graphics.setColor(GRAMA); love.graphics.rectangle("fill", 0, CHAO_Y, W, CHAO * 0.3)
  love.graphics.setColor(TERRA); love.graphics.rectangle("fill", 0, H - CHAO * 0.7, W, CHAO * 0.7)
  faixa(48, 1, function(x)
    love.graphics.setColor(GRAMA_ESCURA)
    love.graphics.polygon("fill", x, CHAO_Y + 2, x + 5, CHAO_Y - 7, x + 10, CHAO_Y + 2)
    love.graphics.polygon("fill", x + 8, CHAO_Y + 2, x + 13, CHAO_Y - 4, x + 18, CHAO_Y + 2)
    love.graphics.setColor(TERRA_ESCURA)
    love.graphics.ellipse("fill", x + 30, H - 22, 5, 3); love.graphics.ellipse("fill", x + 14, H - 9, 3, 2)
  end)
end

local function ovos()
  for _, o in ipairs(jogo.ovos) do
    local bx, bb, w, h = Regras.caixa_ovo(o)
    local bal = math.sin(t * 3 + o.x * 0.02) * 4 -- balança devagar
    local x, y = bx, CHAO_Y - bb - h + bal
    if o.tipo == "dourado" then
      local cx, cy = x + w / 2, y + h / 2
      local p = 0.5 + 0.5 * math.sin(t * 6)
      -- raios girando atrás
      love.graphics.setColor(1, 0.9, 0.35, 0.35 + 0.15 * p)
      for k = 0, 7 do
        local a = t * 1.2 + k * math.pi / 4
        love.graphics.polygon("fill", cx, cy, cx + math.cos(a - 0.12) * w * 1.25, cy + math.sin(a - 0.12) * w * 1.25,
                              cx + math.cos(a + 0.12) * w * 1.25, cy + math.sin(a + 0.12) * w * 1.25)
      end
      -- halo pulsando
      love.graphics.setColor(OURO[1], OURO[2], OURO[3], 0.35 + 0.2 * p)
      love.graphics.circle("fill", cx, cy, w * (0.85 + 0.08 * p))
      love.graphics.setColor(1, 0.97, 0.6, 0.6 + 0.3 * p)
      love.graphics.circle("fill", cx, cy, w * 0.6)
      caber(img["ovo-pascoa"], x, y, w, h)
      love.graphics.setBlendMode("add") -- banho de ouro
      caber(img["ovo-pascoa"], x, y, w, h, 1, {0.8, 0.6, 0.05})
      love.graphics.setBlendMode("alpha")
      -- três estrelinhas rodando em volta
      for k = 0, 2 do
        local a = t * 2.5 + k * math.pi * 2 / 3
        love.graphics.setColor(1, 1, 1, 0.6 + 0.4 * math.sin(t * 9 + k))
        estrela(cx + math.cos(a) * w * 0.85, cy + math.sin(a) * h * 0.65, 5 + 2 * p, t * 3)
      end
    else
      caber(img.ovos[o.cor or 1], x, y, w, h)
    end
  end
end

local function menino()
  -- sombra no chão: menor e mais clara quanto mais alto
  local s = math.max(0.35, 1 - jogo.altura / 400)
  love.graphics.setColor(0, 0, 0, 0.22 * s)
  love.graphics.ellipse("fill", pe_x(), CHAO_Y + 4, 24 * s, 6 * s)
  local q = jogo:quadro()
  local im = q == "pulo" and img["menino-pula"] or img["menino-anda-" .. q]
  if jogo.fase == "inicio" then im = img["menino-anda-" .. (math.floor(t / 0.3) % 2 + 1)] end
  if jogo.correndo and jogo.fase == "jogando" then -- risquinhos de velocidade atrás
    love.graphics.setColor(1, 1, 1, 0.55)
    for k = 0, 2 do
      local ly = CHAO_Y - jogo.altura - P.h * (0.3 + k * 0.22)
      local lx = jogo.x - 14 - ((t * 400 + k * 23) % 30)
      love.graphics.rectangle("fill", lx - 22, ly, 22, 3, 1, 1)
    end
  end
  caber(im, jogo.x, CHAO_Y - jogo.altura - P.h, P.w, P.h)
end

local function efeitos()
  for _, p in ipairs(fx.p) do
    local a = Efeitos.alfa(p)
    if p.tipo == "estrela" then
      love.graphics.setColor(p.cor[1], p.cor[2], p.cor[3], a); estrela(p.x, p.y, p.tam, p.rot)
    elseif p.tipo == "poeira" then
      love.graphics.setColor(p.cor[1], p.cor[2], p.cor[3], a * 0.8); love.graphics.circle("fill", p.x, p.y, p.tam)
    elseif p.tipo == "texto" then
      love.graphics.setFont(fonte.grande)
      love.graphics.setColor(0, 0, 0, a * 0.6); love.graphics.print(p.texto, p.x + 2, p.y + 2)
      love.graphics.setColor(p.cor[1], p.cor[2], p.cor[3], a); love.graphics.print(p.texto, p.x, p.y)
    elseif p.tipo == "confete" then
      love.graphics.push(); love.graphics.translate(p.x, p.y); love.graphics.rotate(p.rot)
      love.graphics.setColor(p.cor[1], p.cor[2], p.cor[3], a)
      love.graphics.rectangle("fill", -p.tam / 2, -p.tam / 4, p.tam, p.tam / 2)
      love.graphics.pop()
    end
  end
end

local function texto_sombra(txt, x, y, f, alinhar, largura, escala)
  love.graphics.setFont(f)
  escala = escala or 1
  love.graphics.push(); love.graphics.translate(x, y); love.graphics.scale(escala)
  love.graphics.setColor(1, 1, 1, 0.9); love.graphics.printf(txt, 1, 1, largura or W, alinhar or "left")
  love.graphics.setColor(0, 0, 0); love.graphics.printf(txt, 0, 0, largura or W, alinhar or "left")
  love.graphics.pop()
end

local function botao(rotulo, cy)
  love.graphics.setFont(fonte.media)
  local w = fonte.media:getWidth(rotulo) + 90
  local x = (W - w) / 2
  local s = 1 + 0.03 * math.sin(t * 4) -- respira, chamando para apertar
  love.graphics.push(); love.graphics.translate(W / 2, cy + 24); love.graphics.scale(s); love.graphics.translate(-W / 2, -cy - 24)
  love.graphics.setColor(VERDE)
  love.graphics.rectangle("fill", x, cy, w, 48, 8, 8)
  love.graphics.setColor(1, 1, 1)
  love.graphics.circle("line", x + 30, cy + 24, 14)
  love.graphics.printf("A", x + 16, cy + 24 - fonte.media:getHeight() / 2, 28, "center")
  love.graphics.print(rotulo, x + 56, cy + 24 - fonte.media:getHeight() / 2)
  love.graphics.pop()
end

local function camada(alfa)
  love.graphics.setColor(0, 0, 0, alfa or 0.7)
  love.graphics.rectangle("fill", 0, 0, W, H)
end

function love.draw()
  cenario()
  ovos()
  menino()
  local f = jogo.fase
  if f ~= "fim" then efeitos() end
  if f == "jogando" or f == "pausado" then
    caber(img["logo-pequeno"], (W - 90) / 2, 8, 90, 50)
    texto_sombra("Ovos: " .. jogo.pontos, 18, 14, fonte.media, "left", 200, 1 + 0.35 * pulso)
    texto_sombra(string.format("Tempo: %.1fs", jogo.tempo), 0, 14, fonte.media, "right", W - 18)
  end
  if f == "inicio" then
    camada(0.6)
    caber(img["logo-grande"], W * 0.15, 20, W * 0.7, 240)
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf("Pegue 10 Ovos de Páscoa!", 0, 280, W, "center")
    love.graphics.setFont(fonte.pequena); love.graphics.setColor(1, 1, 1, 0.85)
    love.graphics.printf("A pula.  No ar, A de novo: pulo duplo!\nSegure a seta para a frente para correr.", 0, 314, W, "center")
    if recorde then
      love.graphics.setColor(OURO); love.graphics.printf(string.format("Recorde: %.1fs", recorde), 0, 360, W, "center")
    end
    botao("Iniciar Jogo", 390)
  elseif f == "fim" then
    camada(0.6)
    efeitos()
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf(string.format("Parabéns!\nVocê pegou %d ovos em %.1fs!", Regras.META, jogo.tempo_final),
                         30, 120, W - 60, "center")
    love.graphics.setFont(fonte.media)
    if bateu then
      local s = 1 + 0.08 * math.sin(t * 6)
      love.graphics.push(); love.graphics.translate(W / 2, 238); love.graphics.scale(s)
      love.graphics.setColor(OURO); love.graphics.printf("Novo recorde!", -W / 2, -14, W, "center")
      love.graphics.pop()
    else
      love.graphics.setColor(1, 1, 1, 0.8)
      love.graphics.printf(string.format("Seu recorde: %.1fs", recorde), 0, 224, W, "center")
    end
    botao("Jogar Novamente", 290)
  elseif f == "pausado" then
    camada(0.55)
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf("Pausado", 0, 180, W, "center")
    love.graphics.setFont(fonte.pequena)
    love.graphics.printf("START continua      SELECT + START sai", 0, 240, W, "center")
  end
end
