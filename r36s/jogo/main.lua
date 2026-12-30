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
local recordes, bateu = {}, false   -- recorde por dificuldade
local medalha = nil
local foco = "jogar"          -- botão marcado na tela inicial / final / pausa: "jogar" ou "sair"
local hora_vis = 0                   -- hora do dia mostrada (chega aos poucos na do jogo)
local estrelas_ceu = {}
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

local function ler_numero(arq)
  local s = love.filesystem.read(arq)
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
  }, "fan", "dynamic")
  img.ovos = pintar_ovos()
  controle.carregar()
  jogo, fx = Regras.novo(), Efeitos.novo()
  for _, d in ipairs(Regras.ORDEM_DIFICULDADE) do recordes[d] = ler_numero("recorde_" .. d .. ".txt") end
  local dif = love.filesystem.read("dificuldade.txt")
  if dif and Regras.DIFICULDADES[dif] then jogo.dificuldade = dif end
  som.musica = love.audio.newSource("musica.ogg", "stream")
  som.musica:setLooping(true); som.musica:setVolume(0.15); som.musica:play()
  for k = 1, 40 do estrelas_ceu[k] = {x = love.math.random() * W, y = love.math.random() * (CHAO_Y - 150), f = love.math.random() * 6} end
  for tecla in (os.getenv("PASCOA_TECLAS") or ""):gmatch("[^,]+") do roteiro[#roteiro + 1] = tecla end
end

local function tocar(s) s:stop(); s:play() end

local P = Regras.PERSONAGEM
local function pe_x() return jogo.x + P.w / 2 end

local function comecar()
  jogo:comecar(); fx:limpar(); bateu, medalha, foco = false, nil, "jogar"
  som.musica:setVolume(0.3); som.musica:play()
end

-- O que cada botão faz em cada tela.
local function acao(b)
  if b == "espera" then return end
  if apertados.select and apertados.start then love.event.quit(); return end
  local f = jogo.fase
  if f == "fim" and love.timer.getTime() - fim_em < 1.0 then return end
  if f == "inicio" or f == "fim" then
    if b == "down" or b == "up" then
      local novo = b == "down" and "sair" or "jogar"
      if novo ~= foco then foco = novo; tocar(som.pulo) end
    elseif b == "a" and foco == "sair" then love.event.quit()
    elseif b == "a" or b == "start" or (b == "b" and foco == "jogar") then comecar()
    elseif b == "left" or b == "right" then
      local antes = jogo.dificuldade
      jogo:mudar_dificuldade(b == "left" and -1 or 1)
      if jogo.dificuldade ~= antes then
        tocar(som.pulo); love.filesystem.write("dificuldade.txt", jogo.dificuldade)
      end
    end
  elseif f == "pausado" then
    if b == "down" or b == "up" then
      local novo = b == "down" and "sair" or "jogar"
      if novo ~= foco then foco = novo; tocar(som.pulo) end
    elseif b == "a" and foco == "sair" then love.event.quit()
    elseif b == "start" or b == "a" or b == "b" then jogo:pausar(); som.musica:play() end
  elseif f == "jogando" then
    if b == "start" then jogo:pausar(); som.musica:pause(); foco = "jogar"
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
  foco = "jogar"
  local d = jogo.dificuldade
  recordes[d], bateu = Regras.recorde(recordes[d], jogo.tempo_final)
  if bateu then love.filesystem.write("recorde_" .. d .. ".txt", string.format("%.2f", recordes[d])) end
  medalha = Regras.medalha(jogo.tempo_final, d)
  som.musica:setVolume(0.15)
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
  if f ~= "pausado" then hora_vis = hora_vis + (jogo:hora() - hora_vis) * math.min(1, dt * 1.5) end
  if f == "inicio" then hora_vis = 0 end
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
    elseif e == "coelho" then tocar(som.duplo)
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

local function mistura(a, b, f) return {a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f} end
local function limitar(x) return math.max(0, math.min(1, x)) end
local TARDE_ALTO, TARDE_BAIXO = {0.45, 0.42, 0.75}, {1, 0.62, 0.45}
local NOITE_ALTO, NOITE_BAIXO = {0.05, 0.07, 0.22}, {0.2, 0.22, 0.45}
-- 0 a 0,4: manhã; 0,4 a 0,7: vira tarde; 0,7 a 1: vira noite.
local function cores_ceu(h)
  local tarde, noite = limitar((h - 0.4) / 0.3), limitar((h - 0.7) / 0.3)
  local alto = mistura(mistura(CEU_ALTO, TARDE_ALTO, tarde), NOITE_ALTO, noite)
  local baixo = mistura(mistura(CEU_BAIXO, TARDE_BAIXO, tarde), NOITE_BAIXO, noite)
  return alto, baixo, noite
end

local function cenario()
  local alto, baixo, noite = cores_ceu(hora_vis)
  img.ceu:setVertex(1, 0, 0, 0, 0, alto[1], alto[2], alto[3], 1)
  img.ceu:setVertex(2, W, 0, 0, 0, alto[1], alto[2], alto[3], 1)
  img.ceu:setVertex(3, W, CHAO_Y, 0, 0, baixo[1], baixo[2], baixo[3], 1)
  img.ceu:setVertex(4, 0, CHAO_Y, 0, 0, baixo[1], baixo[2], baixo[3], 1)
  love.graphics.setColor(1, 1, 1); love.graphics.draw(img.ceu)
  if noite > 0 then
    for _, e in ipairs(estrelas_ceu) do
      love.graphics.setColor(1, 1, 0.9, noite * (0.5 + 0.5 * math.sin(t * 2 + e.f)))
      love.graphics.circle("fill", e.x, e.y, 1.5)
    end
  end
  local sol = limitar(hora_vis / 0.75)
  love.graphics.setColor(1, 0.85 - 0.3 * sol, 0.3, 1 - noite)
  love.graphics.circle("fill", W * 0.82, 70 + sol * (CHAO_Y - 40), 26)
  if noite > 0 then
    local ly = CHAO_Y - noite * (CHAO_Y - 80)
    love.graphics.setColor(0.97, 0.95, 0.85, noite); love.graphics.circle("fill", W * 0.2, ly, 22)
    local a = mistura(alto, baixo, 0.3); love.graphics.setColor(a[1], a[2], a[3], noite)
    love.graphics.circle("fill", W * 0.2 + 9, ly - 5, 19)
  end
  for _, n in ipairs(nuvens) do
    local w = W * n.w
    caber(img.nuvem, W - (n.t / n.dur) * (W * 1.25), H * n.top, w, w * 0.56, n.alfa * (1 - 0.6 * noite))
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
  -- escurece morros, árvores e chão conforme anoitece (ovos e menino continuam claros)
  local tarde = limitar((hora_vis - 0.4) / 0.3)
  if tarde > 0 then
    love.graphics.setColor(0.6, 0.25, 0.2, 0.12 * tarde * (1 - noite)); love.graphics.rectangle("fill", 0, 0, W, H)
  end
  if noite > 0 then
    love.graphics.setColor(0.04, 0.05, 0.2, 0.45 * noite); love.graphics.rectangle("fill", 0, 0, W, H)
  end
end

-- Coelho da Páscoa desenhado com formas simples, pulando.
local function coelho()
  local c = jogo.coelho
  if not c then return end
  local pulo = math.abs(math.sin(c.t * 9)) * 26
  local x, y = c.x, CHAO_Y - pulo
  love.graphics.setColor(0, 0, 0, 0.18); love.graphics.ellipse("fill", x, CHAO_Y + 3, 22 - pulo * 0.3, 5)
  love.graphics.setColor(1, 1, 1)
  love.graphics.ellipse("fill", x + 4, y - 22, 24, 19)
  love.graphics.circle("fill", x + 27, y - 12, 7)
  love.graphics.circle("fill", x - 16, y - 40, 15)
  love.graphics.ellipse("fill", x - 20, y - 70, 5, 17)
  love.graphics.ellipse("fill", x - 9, y - 70, 5, 17)
  love.graphics.setColor(1, 0.7, 0.8)
  love.graphics.ellipse("fill", x - 20, y - 70, 2.5, 12); love.graphics.ellipse("fill", x - 9, y - 70, 2.5, 12)
  love.graphics.circle("fill", x - 30, y - 38, 3)
  love.graphics.setColor(0.15, 0.1, 0.1); love.graphics.circle("fill", x - 21, y - 43, 2.5)
  love.graphics.setColor(0.85, 0.85, 0.85)
  love.graphics.ellipse("fill", x - 6, y - 3, 9, 5); love.graphics.ellipse("fill", x + 16, y - 3, 10, 5)
  love.graphics.setColor(0.72, 0.48, 0.22); love.graphics.polygon("fill", x - 2, y - 30, x + 26, y - 30, x + 22, y - 14, x + 2, y - 14)
  love.graphics.setColor(0.55, 0.34, 0.14); love.graphics.setLineWidth(2); love.graphics.arc("line", "open", x + 12, y - 30, 12, math.pi, 2 * math.pi)
  love.graphics.setLineWidth(1)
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

local texto_sombra
-- Cestinha no placar: cada ovo pego aparece nela, com a cor que tinha (o dourado vale 3 lugares).
local function cesta(x, y)
  local s = 1 + 0.25 * pulso
  love.graphics.push(); love.graphics.translate(x + 70, y + 30); love.graphics.scale(s); love.graphics.translate(-x - 70, -y - 30)
  local lugares = {}
  for _, o in ipairs(jogo.cesta) do
    if o.tipo == "dourado" then for _ = 1, 3 do lugares[#lugares + 1] = "dourado" end
    else lugares[#lugares + 1] = o.cor or 1 end
  end
  for k = 1, math.min(Regras.META, #lugares) do
    local ex = x + 6 + (k - 1) * 13
    local l = lugares[k]
    if l == "dourado" then
      caber(img["ovo-pascoa"], ex, y - 6, 18, 24)
      love.graphics.setBlendMode("add"); caber(img["ovo-pascoa"], ex, y - 6, 18, 24, 1, {0.8, 0.6, 0.05}); love.graphics.setBlendMode("alpha")
    else
      caber(img.ovos[l], ex, y - 6, 18, 24)
    end
  end
  love.graphics.setColor(0.72, 0.48, 0.22)
  love.graphics.polygon("fill", x, y + 16, x + 140, y + 16, x + 130, y + 44, x + 10, y + 44)
  love.graphics.setColor(0.55, 0.34, 0.14); love.graphics.setLineWidth(2)
  for k = 1, 3 do local ly = y + 16 + k * 7; love.graphics.line(x + 3 + k * 2.5, ly, x + 137 - k * 2.5, ly) end
  love.graphics.rectangle("fill", x - 3, y + 13, 146, 6, 3, 3)
  love.graphics.setLineWidth(1)
  love.graphics.pop()
  texto_sombra(jogo.pontos .. "/" .. Regras.META, x + 150, y + 14, fonte.media, "left", 100)
end

function texto_sombra(txt, x, y, f, alinhar, largura, escala)
  love.graphics.setFont(f)
  escala = escala or 1
  love.graphics.push(); love.graphics.translate(x, y); love.graphics.scale(escala)
  love.graphics.setColor(1, 1, 1, 0.9); love.graphics.printf(txt, 1, 1, largura or W, alinhar or "left")
  love.graphics.setColor(0, 0, 0); love.graphics.printf(txt, 0, 0, largura or W, alinhar or "left")
  love.graphics.pop()
end

-- Botão; o marcado fica verde, "respira" e mostra o A. Os outros ficam apagados.
local function botao(rotulo, cy, marcado)
  if marcado == nil then marcado = true end
  love.graphics.setFont(fonte.media)
  local w = fonte.media:getWidth(rotulo) + 90
  local x = (W - w) / 2
  local s = marcado and 1 + 0.03 * math.sin(t * 4) or 1 -- respira, chamando para apertar
  love.graphics.push(); love.graphics.translate(W / 2, cy + 24); love.graphics.scale(s); love.graphics.translate(-W / 2, -cy - 24)
  love.graphics.setColor(marcado and VERDE or {1, 1, 1, 0.18})
  love.graphics.rectangle("fill", x, cy, w, 48, 8, 8)
  love.graphics.setColor(1, 1, 1, marcado and 1 or 0.75)
  if marcado then
    love.graphics.circle("line", x + 30, cy + 24, 14)
    love.graphics.printf("A", x + 16, cy + 24 - fonte.media:getHeight() / 2, 28, "center")
    love.graphics.print(rotulo, x + 56, cy + 24 - fonte.media:getHeight() / 2)
  else
    love.graphics.printf(rotulo, x, cy + 24 - fonte.media:getHeight() / 2, w, "center")
  end
  love.graphics.pop()
end

local CORES_MEDALHA = {ouro = {1, 0.8, 0.15}, prata = {0.82, 0.84, 0.9}, bronze = {0.82, 0.5, 0.25}}
local NOMES_MEDALHA = {ouro = "Medalha de ouro!", prata = "Medalha de prata!", bronze = "Medalha de bronze!"}
local function desenhar_medalha(m, cx, cy)
  local c = CORES_MEDALHA[m]
  love.graphics.setColor(0.85, 0.2, 0.25); love.graphics.polygon("fill", cx - 22, cy - 60, cx - 4, cy - 60, cx + 6, cy - 20, cx - 12, cy - 20)
  love.graphics.setColor(0.2, 0.4, 0.85); love.graphics.polygon("fill", cx + 4, cy - 60, cx + 22, cy - 60, cx + 12, cy - 20, cx - 6, cy - 20)
  local s = 1 + 0.05 * math.sin(t * 4)
  love.graphics.setColor(c[1] * 0.75, c[2] * 0.75, c[3] * 0.75); love.graphics.circle("fill", cx, cy, 30 * s)
  love.graphics.setColor(c); love.graphics.circle("fill", cx, cy, 25 * s)
  caber(img["ovo-pascoa"], cx - 11 * s, cy - 14 * s, 22 * s, 28 * s)
end

local function seletor(cy)
  love.graphics.setFont(fonte.pequena)
  local larg, gap = 110, 14
  local x0 = (W - (3 * larg + 2 * gap)) / 2
  for k, d in ipairs(Regras.ORDEM_DIFICULDADE) do
    local x = x0 + (k - 1) * (larg + gap)
    local sel = d == jogo.dificuldade
    love.graphics.setColor(sel and VERDE or {1, 1, 1, 0.15})
    love.graphics.rectangle("fill", x, cy, larg, 32, 16, 16)
    love.graphics.setColor(1, 1, 1, sel and 1 or 0.7)
    love.graphics.printf(Regras.DIFICULDADES[d].nome, x, cy + 16 - fonte.pequena:getHeight() / 2, larg, "center")
  end
  love.graphics.setColor(1, 1, 1, 0.8)
  love.graphics.polygon("fill", x0 - 22, cy + 16, x0 - 10, cy + 8, x0 - 10, cy + 24)
  local xf = x0 + 3 * larg + 2 * gap
  love.graphics.polygon("fill", xf + 22, cy + 16, xf + 10, cy + 8, xf + 10, cy + 24)
end

local function camada(alfa)
  love.graphics.setColor(0, 0, 0, alfa or 0.7)
  love.graphics.rectangle("fill", 0, 0, W, H)
end

function love.draw()
  cenario()
  coelho()
  ovos()
  menino()
  local f = jogo.fase
  if f ~= "fim" then efeitos() end
  if f == "jogando" or f == "pausado" then
    caber(img["logo-pequeno"], (W - 90) / 2, 8, 90, 50)
    cesta(14, 8)
    texto_sombra(string.format("Tempo: %.1fs", jogo.tempo), 0, 14, fonte.media, "right", W - 18)
  end
  local recorde = recordes[jogo.dificuldade]
  if f == "inicio" then
    camada(0.6)
    caber(img["logo-grande"], W * 0.2, 10, W * 0.6, 195)
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf("Pegue 10 Ovos de Páscoa!", 0, 212, W, "center")
    love.graphics.setFont(fonte.pequena); love.graphics.setColor(1, 1, 1, 0.85)
    love.graphics.printf("A pula.  No ar, A de novo: pulo duplo!\nSegure a seta para a frente para correr.", 0, 252, W, "center")
    seletor(298)
    if recorde then
      love.graphics.setFont(fonte.pequena); love.graphics.setColor(OURO)
      love.graphics.printf(string.format("Recorde: %.1fs", recorde), 0, 340, W, "center")
    end
    botao("Iniciar Jogo", 364, foco == "jogar")
    botao("Sair", 418, foco == "sair")
  elseif f == "fim" then
    camada(0.6)
    efeitos()
    if medalha then desenhar_medalha(medalha, W / 2, 82) end
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf(string.format("Você pegou %d ovos em %.1fs!", Regras.META, jogo.tempo_final), 20, 126, W - 40, "center")
    love.graphics.setFont(fonte.media)
    if medalha then
      local c = CORES_MEDALHA[medalha]; love.graphics.setColor(c)
      love.graphics.printf(NOMES_MEDALHA[medalha], 0, 168, W, "center")
    end
    if bateu then
      local s = 1 + 0.08 * math.sin(t * 6)
      love.graphics.push(); love.graphics.translate(W / 2, 214); love.graphics.scale(s)
      love.graphics.setColor(OURO); love.graphics.printf("Novo recorde!", -W / 2, -14, W, "center")
      love.graphics.pop()
    else
      love.graphics.setColor(1, 1, 1, 0.8)
      love.graphics.printf(string.format("Seu recorde: %.1fs", recorde), 0, 200, W, "center")
    end
    seletor(244)
    botao("Jogar Novamente", 296, foco == "jogar")
    botao("Sair", 352, foco == "sair")
  elseif f == "pausado" then
    camada(0.55)
    love.graphics.setColor(1, 1, 1); love.graphics.setFont(fonte.grande)
    love.graphics.printf("Pausado", 0, 150, W, "center")
    botao("Continuar", 216, foco == "jogar")
    botao("Sair", 272, foco == "sair")
  end
end
