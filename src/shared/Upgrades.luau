local function p10(exp: number): string
return "1" .. string.rep("0", exp)
end

local function listaPrecos(exps: { number }): { string }
local out = table.create(#exps)
for i, e in exps do out[i] = p10(e) end
return out
end

local U = {
TamanhosPlot = { 12, 16, 20, 24, 28, 32 },
PercentualPorNivel = 20,
PercentualVelocidadePorNivel = 60,
PercentualCadenciaPorNivel = 10,
PercentualSinergiaPorNivel = 3,
PercentualCalibracaoUsosPorNivel = 10,
PercentualCalibracaoMultPorNivel = 2,
PercentualRessonanciaPorNivel = 4,
MaxCopiasRessonancia = 6,
PercentualCraftModPorNivel = 15,
FatoresEscala = { "1", "2", "5", "15", "50", "200" },
CapitaisIniciais = { "0", "10000", "10000000", "10000000000", "10000000000000", "10000000000000000" },
}

U.Itens = {
-- Upgrades de ciclo (resetam ao renascer)
{
Id = "Extracao", Nome = "Qualidade da extração", Permanente = false,
Descricao = "Multiplica o valor base dos minérios (×2 até ×200).",
Renascimentos = 1, RenascimentosPorNivel = { 1, 4, 10, 20, 32 },
Precos = listaPrecos({ 12, 26, 48, 88, 145 }),
},
{
Id = "Fundicao", Nome = "Eficiência de fundição", Permanente = false,
Descricao = "Multiplica o pagamento das fornalhas (×2 até ×200).",
Renascimentos = 1, RenascimentosPorNivel = { 1, 4, 10, 20, 32 },
Precos = listaPrecos({ 12, 26, 48, 88, 145 }),
},
{
Id = "Motores", Nome = "Motores das esteiras", Permanente = false,
Descricao = "Libera velocidades maiores nas esteiras (+60%/nv, até 400%).",
Renascimentos = 1, RenascimentosPorNivel = { 1, 3, 8, 16, 26 },
Precos = listaPrecos({ 10, 22, 38, 66, 105 }),
},
{
Id = "Cadencia", Nome = "Cadência de extração", Permanente = false,
Descricao = "Reduz o intervalo das mineradoras (-10%/nv, até 2× mais rápido).",
Renascimentos = 1, RenascimentosPorNivel = { 1, 4, 10, 18, 30 },
Precos = listaPrecos({ 14, 28, 50, 86, 138 }),
},
{
Id = "Sinergia", Nome = "Sinergia de linha", Permanente = false,
Descricao = "Aplica +3%/nv ao valor atual do minério a cada novo modificador distinto.",
Renascimentos = 2, RenascimentosPorNivel = { 2, 6, 14, 24, 36 },
Precos = listaPrecos({ 18, 36, 66, 112, 175 }),
},
{
Id = "Calibracao", Nome = "Calibração dos modificadores", Permanente = false,
Descricao = "+10%/nv usos (Limite ≥ 2) e +2%/nv no multiplicador de todo modificador.",
Renascimentos = 5, RenascimentosPorNivel = { 5, 12, 22, 32, 42 },
Precos = listaPrecos({ 28, 54, 92, 142, 205 }),
},
-- Upgrades permanentes (sobrevivem ao renascimento; resetam na Ascensão)
{
Id = "Expansao", Nome = "Expansão da plot", Permanente = true,
Descricao = "Amplia largura, comprimento e altura da plot (até 32³). Permanente.",
Renascimentos = 1, RenascimentosPorNivel = { 1, 5, 15, 25, 38 },
Precos = listaPrecos({ 15, 34, 68, 115, 180 }),
},
{
Id = "CapitalInicial", Nome = "Capital inicial", Permanente = true,
Descricao = "Inicia cada renascimento com saldo garantido ($10K até $10Qd). Permanente.",
Renascimentos = 2, RenascimentosPorNivel = { 2, 6, 12, 20, 30 },
Precos = listaPrecos({ 20, 38, 64, 98, 140 }),
},
{
Id = "Ressonancia", Nome = "Ressonância de cópias", Permanente = true,
Descricao = "Cópias extras de Renascimento fortalecem a 1ª peça (+4%/nv composto). Permanente.",
Renascimentos = 5, RenascimentosPorNivel = { 5, 12, 20, 30, 40 },
Precos = listaPrecos({ 32, 58, 92, 135, 188 }),
},
{
Id = "MaestriaCraft", Nome = "Maestria de forja", Permanente = true,
Descricao = "Fortalece peças de Craft (×2..×200 em miner./fornalhas e +15%/nv em mods). Permanente.",
Renascimentos = 8, RenascimentosPorNivel = { 8, 16, 26, 36, 46 },
Precos = listaPrecos({ 42, 76, 118, 168, 225 }),
},
}

function U.Item(id)
for _, item in U.Itens do
if item.Id == id then return item end
end
return nil
end

function U.RenascimentosNecessarios(item, proximoNivel: number): number
if not item then return 0 end
local porNivel = item.RenascimentosPorNivel
if type(porNivel) == "table" and porNivel[proximoNivel] ~= nil then
return porNivel[proximoNivel]
end
return item.Renascimentos or 0
end

function U.Valido(n, id)
local item = id and U.Item(id)
return type(n) == "number" and n % 1 == 0 and n >= 0 and n <= (item and #item.Precos or 5)
end

function U.Nivel(dados, id)
if type(dados) ~= "table" then return 0 end
local n = if id == "Expansao" then dados.ExpansaoPlot else (type(dados.Upgrades) == "table" and dados.Upgrades[id])
return if U.Valido(n, id) then n else 0
end

function U.Fator(n)
return U.FatoresEscala[(U.Valido(n) and n or 0) + 1] or "1"
end

function U.CapitalInicial(n)
return U.CapitaisIniciais[(U.Valido(n) and n or 0) + 1] or "0"
end

return U