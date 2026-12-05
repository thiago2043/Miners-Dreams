local InteiroGrande = require(script.Parent.InteiroGrande)

local function limparDecimal(s: string): string
if s:find("%.") then
s = (s:gsub("0+$", ""):gsub("%.$", ""))
end
return if s == "" then "0" else s
end

local function numeroLimpo(v: number): string
return limparDecimal(string.format("%.4f", v))
end

local function log10Inteiro(s: string): number
local limpo = (s or "0"):gsub("^0+", "")
if limpo == "" then return -math.huge end
local cabeca = limpo:sub(1, 15)
return (#limpo - #cabeca) + math.log10(tonumber(cabeca) or 1)
end

local function log10ParaInteiro(logVal: number): string
local exp = math.floor(logVal)
local mant = 10 ^ (logVal - exp)
local sig = math.floor(mant * 10 + 0.5)
if sig >= 100 then
sig = 10
exp += 1
end
local zeros = exp - 1
if zeros < 0 then
return tostring(math.max(1, math.floor(10 ^ logVal + 0.5)))
end
return tostring(sig) .. string.rep("0", zeros)
end

-- PRNG deterministico (LCG) para garantir valores 100% identicos entre Servidor e Cliente.
local function novoRng(semente: number)
local estado = semente % 4294967296
local function proximo(): number
estado = (estado * 1664525 + 1013904223) % 4294967296
return estado / 4294967296
end
return function(a: number, b: number): number
return a + proximo() * (b - a)
end
end

local function fatorUniforme(alvo: number, etapas: number): (string, number)
local raiz = alvo ^ (1 / etapas)
local v
if raiz < 2.5 then
v = math.floor(raiz * 20 + 0.5) / 20
elseif raiz < 6 then
v = math.floor(raiz * 10 + 0.5) / 10
else
v = math.floor(raiz * 4 + 0.5) / 4
end
v = math.max(1.15, v)
local s = numeroLimpo(v)
local prod = 1
for _ = 1, etapas do prod *= tonumber(s) :: number end
return s, prod
end

local function fatorarFaixas(alvo: number, etapas: number, rand): ({ string }, string, number)
if etapas == 1 then
local v
if alvo < 6 then
v = math.floor(alvo * 10 + 0.5) / 10
elseif alvo < 20 then
v = math.floor(alvo * 4 + 0.5) / 4
elseif alvo < 60 then
v = math.floor(alvo * 2 + 0.5) / 2
else
v = math.floor(alvo + 0.5)
end
v = math.max(1.2, v)
local s = numeroLimpo(v)
return { s }, s, tonumber(s) :: number
end

local fatores = table.create(etapas)
local restante = alvo
for i = 1, etapas do
local faltam = etapas - i + 1
local ideal = restante ^ (1 / faltam)
if i < etapas then
ideal *= rand(0.92, 1.09)
end
local val
if ideal < 2.5 then
val = math.floor(ideal * 20 + 0.5) / 20
elseif ideal < 6 then
val = math.floor(ideal * 10 + 0.5) / 10
elseif ideal < 15 then
val = math.floor(ideal * 4 + 0.5) / 4
else
val = math.floor(ideal * 2 + 0.5) / 2
end
val = math.max(1.15, val)
fatores[i] = val
restante /= val
end
table.sort(fatores)
local faixas = table.create(etapas)
local prodStr = "1"
local prodNum = 1
for i, f in fatores do
local s = numeroLimpo(f)
faixas[i] = s
prodStr = limparDecimal(InteiroGrande.multiplicarDecimal(prodStr, s))
prodNum *= tonumber(s) :: number
end
return faixas, prodStr, prodNum
end

local function gerarSerieSuave(
itens: { any },
logIni: number,
logFim: number,
fixosInicio: number,
coroaFinalLog: number?,
semente: number,
uniformeAte: number?
)
local rand = novoRng(semente)
local n = #itens
local nVar = if coroaFinalLog then (n - 1) else n
local baseLogs = table.create(n)
for i = fixosInicio + 1, nVar do
local t = (i - fixosInicio - 1) / math.max(1, nVar - fixosInicio - 1)
baseLogs[i] = logIni + t * (logFim - logIni)
end

local resultados = table.create(n)
local prevA, prevG, ultVal = 0, -math.huge, nil
if fixosInicio > 0 then
for i = 1, fixosInicio do
local it = itens[i]
resultados[i] = {
Id = it.Id,
Uniforme = it.MultPorEtapa,
Faixas = nil,
MultStr = nil,
MultNum = it.MultAtual,
Log = math.log10(it.MultAtual),
}
end
local somaA, somaG = 0, 0
local iniBl = math.floor((fixosInicio - 1) / 5) * 5 + 1
local qtdBl = fixosInicio - iniBl + 1
for i = iniBl, fixosInicio do
somaA += resultados[i].MultNum
somaG += resultados[i].Log
end
prevA, prevG = somaA / qtdBl, somaG / qtdBl
ultVal = resultados[fixosInicio].MultNum
end

local gInicio = fixosInicio + 1
while gInicio <= nVar do
local gFim = math.min(gInicio + 4, nVar)
local tam = gFim - gInicio + 1
local alvoG = 0
for i = gInicio, gFim do alvoG += baseLogs[i] end
alvoG /= tam

local melhor, melhorErro = nil, math.huge
for _ = 1, 900 do
local offs = table.create(tam)
local mediaOff = 0
for k = 1, tam do
local o = rand(-0.055, 0.055)
offs[k] = o
mediaOff += o
end
mediaOff /= tam
for k = 1, tam do offs[k] -= mediaOff end

if tam >= 4 then
local quedas, mn, mx = 0, math.huge, -math.huge
local antC = nil
for k = 1, tam do
local c = baseLogs[gInicio + k - 1] + offs[k]
if c < mn then mn = c end
if c > mx then mx = c end
if antC and c < antC - 0.010 then quedas += 1 end
antC = c
end
if quedas < 1 or (mx - mn) < 0.048 then continue end
end

local gres = table.create(tam)
local pv = ultVal
local ok = true
local mnV, mxV, somaA, somaG = math.huge, -math.huge, 0, 0

for k = 1, tam do
local idx = gInicio + k - 1
local it = itens[idx]
local alvo = math.max(1.2, 10 ^ (baseLogs[idx] + offs[k]))
local unif, fx, ms, mf
if uniformeAte and idx <= uniformeAte then
unif, mf = fatorUniforme(alvo, it.Etapas)
else
fx, ms, mf = fatorarFaixas(alvo, it.Etapas, rand)
end
if pv then
local razao = mf / pv
if razao > 1.28 or razao < 0.80 then
ok = false
break
end
end
pv = mf
if mf < mnV then mnV = mf end
if mf > mxV then mxV = mf end
local ml = math.log10(mf)
somaA += mf
somaG += ml
gres[k] = { Id = it.Id, Uniforme = unif, Faixas = fx, MultStr = ms, MultNum = mf, Log = ml }
end
if not ok then continue end
if tam >= 2 and (mxV / mnV) > 1.35 then continue end

local am, gm = somaA / tam, somaG / tam
if prevA > 0 and (am <= prevA * 1.02 or gm <= prevG + 0.008) then continue end

local err = math.abs(gm - alvoG)
if err < melhorErro then
melhor, melhorErro = { Res = gres, A = am, G = gm }, err
if err <= 0.025 then break end
end
end

if not melhor then return nil end
for k = 1, tam do resultados[gInicio + k - 1] = melhor.Res[k] end
prevA, prevG = melhor.A, melhor.G
ultVal = melhor.Res[tam].MultNum
gInicio = gFim + 1
end

if coroaFinalLog then
local it = itens[n]
local fx, ms, mf = fatorarFaixas(10 ^ coroaFinalLog, it.Etapas, rand)
resultados[n] = { Id = it.Id, Faixas = fx, MultStr = ms, MultNum = mf, Log = math.log10(mf) }
end
return resultados
end

local function verificarBlocos5(listaIds: { string }, mapa: { [string]: any }): boolean
local prevA, prevG = 0, -math.huge
local i = 1
while i <= #listaIds do
local fim = math.min(i + 4, #listaIds)
local sa, sg, n = 0, 0, fim - i + 1
for k = i, fim do
local r = mapa[listaIds[k]]
sa += r.MultNum
sg += r.Log
end
local am, gm = sa / n, sg / n
if am <= prevA or gm <= prevG then return false end
prevA, prevG = am, gm
i = fim + 1
end
return true
end

local function valorMineradoraPorPreco(pLog: number): number
local t = math.clamp((pLog - 35) / (300 - 35), 0, 1)
return 9.2 + (t ^ 0.92) * (25.5 - 9.2)
end

local function multFornalhaPorPreco(pLog: number): number
local t = math.clamp((pLog - 35) / (300 - 35), 0, 1)
return 2.2 + (t ^ 0.92) * (18.5 - 2.2)
end

local function compDoTipo(item, tipo: string)
for _, c in item.Componentes or {} do
if c.Tipo == tipo then return c end
end
return nil
end

local function numeroCodigo(cod: string?): number
if not cod then return 0 end
return tonumber(cod:match("(%d+)$")) or 0
end

return function(catalogo)
local lojaBaseMods, lojaExpMods, lojaIntMods, rrMods, craftMods = {}, {}, {}, {}, {}
local lojaExpMin, lojaExpForn, lojaIntMin, lojaIntForn = {}, {}, {}, {}
local rrMin, rrForn, craftMin, craftForn = {}, {}, {}, {}

for id, item in catalogo do
-- Ignora maquinas pos-Ascensao e itens sem componentes de producao (esteiras, parede, elevador)
if (item.AscensoesMinimas or 0) > 0 then continue end
local solt = compDoTipo(item, "Soltador")
local vend = compDoTipo(item, "Vendedor")
local mod = compDoTipo(item, "Modificador")

if item.Receita then
item.Craft = true
if solt then
solt.Craft = true
table.insert(craftMin, { Id = id, Item = item, Comp = solt, Ord = numeroCodigo(item.CodigoVisual) })
elseif vend then
vend.Craft = true
table.insert(craftForn, { Id = id, Item = item, Comp = vend, Ord = numeroCodigo(item.CodigoVisual) })
elseif mod then
mod.Craft = true
table.insert(craftMods, { Id = id, Item = item, Comp = mod, Etapas = mod.Etapas, Ord = numeroCodigo(item.CodigoVisual) })
end
elseif item.Renascimento then
if solt then
table.insert(rrMin, { Id = id, Item = item, Comp = solt, Lote = item.LoteRenascimento or 0 })
elseif vend then
table.insert(rrForn, { Id = id, Item = item, Comp = vend, Lote = item.LoteRenascimento or 0 })
elseif mod then
mod.MaquinaId = id
table.insert(rrMods, { Id = id, Item = item, Comp = mod, Etapas = mod.Etapas, Lote = item.LoteRenascimento or 0, Cod = mod.TipoModificador or id })
end
elseif item.AntesDaAscensao then
if solt then
table.insert(lojaIntMin, { Id = id, Item = item, Comp = solt, Ord = numeroCodigo(item.CodigoVisual) })
elseif vend then
table.insert(lojaIntForn, { Id = id, Item = item, Comp = vend, Ord = numeroCodigo(item.CodigoVisual) })
elseif mod then
table.insert(lojaIntMods, { Id = id, Item = item, Comp = mod, Etapas = mod.Etapas, Ord = numeroCodigo(item.CodigoVisual) })
end
elseif item.CodigoVisual then
-- LojaExpansao (LM/LF/LX)
if solt then
table.insert(lojaExpMin, { Id = id, Item = item, Comp = solt, PrecoLog = log10Inteiro(item.Preco), Ord = numeroCodigo(item.CodigoVisual) })
elseif vend then
table.insert(lojaExpForn, { Id = id, Item = item, Comp = vend, PrecoLog = log10Inteiro(item.Preco), Ord = numeroCodigo(item.CodigoVisual) })
elseif mod then
table.insert(lojaExpMods, { Id = id, Item = item, Comp = mod, Etapas = mod.Etapas, PrecoLog = log10Inteiro(item.Preco), Ord = numeroCodigo(item.CodigoVisual) })
end
elseif mod then
-- LojaBase modificadores
local mPorEtapa = tonumber(mod.Multiplicador) or 1
table.insert(lojaBaseMods, {
Id = id, Item = item, Comp = mod, Etapas = mod.Etapas,
PrecoLog = log10Inteiro(item.Preco), MultPorEtapa = mod.Multiplicador,
MultAtual = mPorEtapa ^ mod.Etapas,
})
end
end

-- Ordenacoes canonicas
table.sort(lojaBaseMods, function(a, b) return if math.abs(a.PrecoLog - b.PrecoLog) > 1e-6 then a.PrecoLog < b.PrecoLog else a.Id < b.Id end)
table.sort(lojaExpMods, function(a, b) return a.Ord < b.Ord end)
table.sort(lojaIntMods, function(a, b) return a.Ord < b.Ord end)
table.sort(lojaIntMin, function(a, b) return a.Ord < b.Ord end)
table.sort(lojaIntForn, function(a, b) return a.Ord < b.Ord end)
table.sort(rrMin, function(a, b) return a.Lote < b.Lote end)
table.sort(rrForn, function(a, b) return a.Lote < b.Lote end)
table.sort(rrMods, function(a, b) return if a.Lote ~= b.Lote then a.Lote < b.Lote else a.Cod < b.Cod end)
table.sort(craftMin, function(a, b) return a.Ord < b.Ord end)
table.sort(craftForn, function(a, b) return a.Ord < b.Ord end)
table.sort(craftMods, function(a, b) return a.Ord < b.Ord end)

-- 1. Mineradoras e Fornalhas (zero inversoes + ondas progressivas na Loja)
for _, r in lojaExpMin do
r.Comp.Minerio.Valor = log10ParaInteiro(valorMineradoraPorPreco(r.PrecoLog))
end
for _, r in lojaExpForn do
r.Comp.Multiplicador = log10ParaInteiro(multFornalhaPorPreco(r.PrecoLog))
end

for i, r in lojaIntMin do
local t = (i - 1) / math.max(1, #lojaIntMin - 1)
local pLog = 68 + t * (294 - 68)
r.Item.Preco = log10ParaInteiro(pLog)
r.Comp.Minerio.Valor = log10ParaInteiro(valorMineradoraPorPreco(pLog))
end
for i, r in lojaIntForn do
local t = (i - 1) / math.max(1, #lojaIntForn - 1)
local pLog = 72 + t * (298 - 72)
r.Item.Preco = log10ParaInteiro(pLog)
r.Comp.Multiplicador = log10ParaInteiro(multFornalhaPorPreco(pLog))
end

for i, r in rrMin do
local t = (i - 1) / math.max(1, #rrMin - 1)
r.Comp.Minerio.Valor = log10ParaInteiro(9.0 + t * (22.0 - 9.0))
end
for i, r in rrForn do
local t = (i - 1) / math.max(1, #rrForn - 1)
r.Comp.Multiplicador = log10ParaInteiro(2.0 + t * (15.0 - 2.0))
end

for i, r in craftMin do
local valLog = if r.Item.CodigoVisual == "CM10" then 28.5 else (10.8 + ((i - 1) / math.max(1, #craftMin - 2)) * (25.0 - 10.8))
r.Comp.Minerio.Valor = log10ParaInteiro(valLog)
end
for i, r in craftForn do
local mLog = if r.Item.CodigoVisual == "CF10" then 21.5 else (3.6 + ((i - 1) / math.max(1, #craftForn - 2)) * (18.0 - 3.6))
r.Comp.Multiplicador = log10ParaInteiro(mLog)
end

-- 2. Modificadores da Loja Unificada (133 pecas: Bloco 1 intacto + #6..#133 suaves, 27/27 blocos de 5 crescentes)
for i, r in lojaIntMods do
local t = (i - 1) / math.max(1, #lojaIntMods - 1)
local pLog = 64 + t * (302 - 64)
r.PrecoLog = pLog
r.Item.Preco = log10ParaInteiro(pLog)
end
for _, r in lojaExpMods do
end

local lojaUnificada = {}
for _, r in lojaBaseMods do table.insert(lojaUnificada, r) end
for _, r in lojaExpMods do table.insert(lojaUnificada, r) end
for _, r in lojaIntMods do table.insert(lojaUnificada, r) end
table.sort(lojaUnificada, function(a, b)
if math.abs(a.PrecoLog - b.PrecoLog) > 1e-6 then return a.PrecoLog < b.PrecoLog end
return a.Id < b.Id
end)

local idsExp = table.create(#lojaExpMods)
for i, r in lojaExpMods do idsExp[i] = r.Id end
local idsInt = table.create(#lojaIntMods)
for i, r in lojaIntMods do idsInt[i] = r.Id end

local resLoja = nil
for semente = 100, 350 do
local cand = gerarSerieSuave(lojaUnificada, 0.33, 1.56, 5, nil, semente, #lojaBaseMods)
if cand then
local mapa = {}
for _, x in cand do mapa[x.Id] = x end
if verificarBlocos5(idsExp, mapa) and verificarBlocos5(idsInt, mapa) then
resLoja = cand
break
end
end
end
assert(resLoja, "Falha ao gerar curva balanceada da Loja.")

local mapaLoja = {}
for _, x in resLoja do mapaLoja[x.Id] = x end
for i = 6, #lojaUnificada do
local r = lojaUnificada[i]
local res = mapaLoja[r.Id]
if res.Uniforme then
r.Comp.Multiplicador = res.Uniforme
else
r.Comp.Multiplicador = res.MultStr
r.Comp.MultiplicadoresFaixas = res.Faixas
end
end

-- 3. Modificadores de Renascimento (46 pecas: 10/10 blocos de 5 crescentes)
local resRR = nil
for semente = 100, 250 do
resRR = gerarSerieSuave(rrMods, 1.02, 1.58, 0, nil, semente, nil)
if resRR then break end
end
assert(resRR, "Falha ao gerar curva balanceada de Renascimento.")
for i, r in rrMods do
r.Comp.Multiplicador = resRR[i].MultStr
r.Comp.MultiplicadoresFaixas = resRR[i].Faixas
end

-- 4. Modificadores de Craft (30 pecas: 6/6 blocos de 5 crescentes + Convergencia no topo)
local resCraft = nil
for semente = 100, 250 do
resCraft = gerarSerieSuave(craftMods, 1.15, 1.84, 0, 3.40, semente, nil)
if resCraft then break end
end
assert(resCraft, "Falha ao gerar curva balanceada de Craft.")
for i, r in craftMods do
r.Comp.Multiplicador = resCraft[i].MultStr
r.Comp.MultiplicadoresFaixas = resCraft[i].Faixas
end
end