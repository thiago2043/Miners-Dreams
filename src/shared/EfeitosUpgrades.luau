local I = require(script.Parent.InteiroGrande)
local U = require(script.Parent.Upgrades)

local E = {}

local function fatorPercentual(percentual: number): string
if percentual <= 0 then return "1" end
local intPart = 1 + math.floor(percentual / 100)
local decPart = percentual % 100
if decPart == 0 then return tostring(intPart) end
local s = string.format("%d.%02d", intPart, decPart)
return (s:gsub("0+$", ""):gsub("%.$", ""))
end

function E.Nivel(jogador, id)
local n = jogador and jogador:GetAttribute("Upgrade_" .. id)
return if U.Valido(n, id) then n else 0
end

function E.Extracao(valor, nivel)
return I.multiplicarArredondado(valor, U.Fator(nivel))
end

function E.Fundicao(valor, nivel)
return I.multiplicarArredondado(valor, U.Fator(nivel))
end

function E.MaestriaCraftBase(valor, nivel)
if not nivel or nivel <= 0 then return valor end
return I.multiplicarArredondado(valor, U.Fator(nivel))
end

function E.Velocidade(velocidade, nivel)
return velocidade * (1 + (nivel or 0) * U.PercentualVelocidadePorNivel / 100)
end

function E.IntervaloCadencia(intervalo, nivel)
  local n = if U.Valido(nivel, "Cadencia") then nivel else 0
  local bruto = intervalo * (1 - n * U.PercentualCadenciaPorNivel / 100)
  return math.max(0.01, math.floor(bruto * 100 + 0.5) / 100)
end

function E.FatorSinergia(nivel): string
local n = if U.Valido(nivel, "Sinergia") then nivel else 0
return fatorPercentual(n * U.PercentualSinergiaPorNivel)
end

function E.Sinergia(valor, nivel)
if not nivel or nivel <= 0 then return valor end
return I.multiplicarArredondado(valor, E.FatorSinergia(nivel))
end

function E.FatorCalibracaoMult(nivel): string
local n = if U.Valido(nivel, "Calibracao") then nivel else 0
return fatorPercentual(n * U.PercentualCalibracaoMultPorNivel)
end

function E.FatorCraftModificador(nivel): string
local n = if U.Valido(nivel, "MaestriaCraft") then nivel else 0
return fatorPercentual(n * U.PercentualCraftModPorNivel)
end

function E.FatorRessonancia(nivel, copiasExtras): string
local n = if U.Valido(nivel, "Ressonancia") then nivel else 0
local c = math.clamp(math.floor(copiasExtras or 0), 0, U.MaxCopiasRessonancia)
if n <= 0 or c <= 0 then return "1" end
local porCopia = fatorPercentual(n * U.PercentualRessonanciaPorNivel)
local total = "1"
for _ = 1, c do
total = I.multiplicarDecimal(total, porCopia)
end
return total
end

function E.MultiplicadorTotalModificador(componente)
local fator = componente.Multiplicador or "1"
if componente.MultiplicadoresFaixas then return fator end
local total = fator
for _ = 2, componente.Etapas or 1 do
total = I.multiplicarDecimal(total, fator)
end
return total
end

-- Calibracao suave: nunca dobra pecas de Limite 1 (evita degrau de +200 OOM); aumenta +10%/nv em Limite >= 2.
function E.UsosModificador(limite, nivel)
if limite == nil then return nil end
local n = if U.Valido(nivel, "Calibracao") then nivel else 0
if n <= 0 or limite <= 1 then return limite end
return math.min(2 ^ 53 - 1, math.floor(limite * (1 + n * U.PercentualCalibracaoUsosPorNivel / 100) + 0.5))
end

return E