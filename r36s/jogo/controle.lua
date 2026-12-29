-- Lê o mapa de botões do menu completo (es_input.cfg) para usar os mesmos botões.
local controle = {}

local PADRAO = {[0] = "a", [1] = "b", [2] = "x", [3] = "y", [8] = "select", [9] = "start",
                [14] = "up", [15] = "down", [16] = "left", [17] = "right"}

function controle.carregar(caminho)
  local mapa = {}
  local f = io.open(caminho or "/etc/emulationstation/es_input.cfg", "r")
  if f then
    local txt = f:read("*a"); f:close()
    for nome, id in txt:gmatch('<input name="(%w+)" type="button" id="(%d+)"') do
      if nome ~= "hotkeyenable" then mapa[tonumber(id)] = nome end
    end
  end
  if next(mapa) == nil then mapa = PADRAO end
  controle.mapa = mapa
end

-- LÖVE numera botões a partir de 1; o menu a partir de 0.
function controle.botao(indice_love) return controle.mapa and controle.mapa[indice_love - 1] end

controle.TECLAS = {left = "left", right = "right", up = "up", down = "down",
                   ["return"] = "a", z = "a", x = "b", escape = "start", space = "start"}

return controle
