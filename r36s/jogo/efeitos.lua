-- Efeitos de festa (partículas), sem desenho: estrelinhas, "+1", poeira e confete.
local Efeitos = {}
Efeitos.__index = Efeitos

local CORES_CONFETE = {{1, 0.35, 0.45}, {1, 0.8, 0.2}, {0.35, 0.8, 1}, {0.5, 0.9, 0.4}, {0.85, 0.5, 1}}

function Efeitos.novo(aleatorio)
  return setmetatable({p = {}, r = aleatorio or math.random}, Efeitos)
end

function Efeitos:add(p) p.total = p.vida; self.p[#self.p + 1] = p end

function Efeitos:estrelas(x, y, cor, n)
  for i = 1, n do
    local ang = (i / n) * math.pi * 2 + self.r() * 0.6
    local vel = 90 + self.r() * 80
    self:add({tipo = "estrela", x = x, y = y, vx = math.cos(ang) * vel, vy = math.sin(ang) * vel,
              g = 120, vida = 0.6, tam = 5 + self.r() * 3, cor = cor, rot = self.r() * 6})
  end
end

function Efeitos:texto(x, y, texto, cor)
  self:add({tipo = "texto", x = x, y = y, vx = 0, vy = -70, g = 0, vida = 0.9, texto = texto, cor = cor or {1, 1, 1}})
end

function Efeitos:poeira(x, y)
  for i = 1, 6 do
    local lado = (i % 2 == 0) and 1 or -1
    self:add({tipo = "poeira", x = x, y = y, vx = lado * (40 + self.r() * 50), vy = -(15 + self.r() * 25),
              g = 60, vida = 0.4, tam = 4 + self.r() * 4, cor = {0.85, 0.75, 0.6}})
  end
end

function Efeitos:confete(largura, n)
  for i = 1, n do
    self:add({tipo = "confete", x = self.r() * largura, y = -10 - self.r() * 300, vx = (self.r() - 0.5) * 60,
              vy = 90 + self.r() * 80, g = 0, vida = 3.5 + self.r() * 1.5, tam = 6 + self.r() * 4,
              cor = CORES_CONFETE[(i - 1) % #CORES_CONFETE + 1], rot = self.r() * 6, giro = (self.r() - 0.5) * 10})
  end
end

function Efeitos:atualizar(dt)
  for i = #self.p, 1, -1 do
    local p = self.p[i]
    p.vida = p.vida - dt
    if p.vida <= 0 then table.remove(self.p, i)
    else
      p.vy = p.vy + p.g * dt
      p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
      if p.giro then p.rot = p.rot + p.giro * dt end
      if p.tipo == "confete" then p.vx = p.vx + math.sin(p.vida * 5) * 20 * dt end -- balança caindo
    end
  end
end

function Efeitos:limpar() self.p = {} end

-- Some aos poucos na última metade da vida.
function Efeitos.alfa(p) return math.min(1, p.vida / (p.total * 0.5)) end

return Efeitos
