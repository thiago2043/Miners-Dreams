local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Abreviar = require(Shared.AbreviarInteiro)
local EscalaCW = require(Shared.EscalaConwayWechsler)

local Formatar = {}

function Formatar.Modo(jogador)
jogador = jogador or Players.LocalPlayer
return jogador and jogador:GetAttribute("NotacaoNumerica")
end

function Formatar.Inteiro(valor, jogador)
return Abreviar(valor, false, Formatar.Modo(jogador))
end

function Formatar.Potencia10(expoente, jogador)
if expoente < 3 then
return "1" .. string.rep("0", math.max(0, math.floor(expoente)))
end
local modo = Formatar.Modo(jogador)
if modo == "Científica" then
return "1e" .. string.format("%.0f", expoente)
end
local resto = expoente % 3
local base = "1" .. string.rep("0", resto)
local grupo = math.floor(expoente / 3)
if modo == "Semicientífica" then
return base .. "e" .. string.format("%.0f", grupo * 3)
end
local sufixo = EscalaCW.Sufixo(grupo)
return base .. (sufixo or ("e" .. string.format("%.0f", grupo * 3)))
end

return Formatar