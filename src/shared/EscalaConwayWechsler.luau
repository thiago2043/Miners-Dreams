local EscalaCW = {}

local SMALL_EN = { [0] = "n", "m", "b", "tr", "quadr", "quint", "sext", "sept", "oct", "non" }
local SMALL_PT = { [0] = "n", "m", "b", "tr", "quatr", "quint", "sext", "sept", "oct", "non" }

local TENS = {
[0] = { "", "" },
{ "deci", "N" },
{ "viginti", "MS" },
{ "triginta", "NS" },
{ "quadraginta", "NS" },
{ "quinquaginta", "NS" },
{ "sexaginta", "N" },
{ "septuaginta", "N" },
{ "octoginta", "MX" },
{ "nonaginta", "" },
}

local HUNDREDS = {
[0] = { "", "" },
{ "centi", "NX" },
{ "ducenti", "N" },
{ "trecenti", "NS" },
{ "quadringenti", "NS" },
{ "quingenti", "NS" },
{ "sescenti", "N" },
{ "septingenti", "N" },
{ "octingenti", "MX" },
{ "nongenti", "" },
}

local SUF_SMALL = { [0] = "Ni", "M", "B", "T", "Qd", "Qn", "Sx", "Sp", "O", "N" }
local SUF_HIGH  = { [0] = "Ni", "Mi", "Bi", "Ti", "Qdi", "Qni", "Sxi", "Spi", "Oi", "Nni" }
local SUF_U     = { [0] = "", "U", "D", "T", "Qa", "Qi", "Sx", "Sp", "O", "N" }
local SUF_T     = { [0] = "", "De", "Vi", "Tg", "Qag", "Qig", "Sxg", "Spg", "Og", "Ng" }
local SUF_H     = { [0] = "", "Ce", "Dc", "Tc", "Qdc", "Qnc", "Sxc", "Spc", "Oc", "Nc" }

local cacheSufixo = { [0] = "", [1] = "K" }
local cacheNomePT = { [1] = "mil" }
local cacheNomeEN = { [1] = "thousand" }
local mapaSufixos = nil

local function stemTriade(d: number, idioma: string): string
if d < 10 then
return if idioma == "en" then SMALL_EN[d] else SMALL_PT[d]
end
local u = d % 10
local t = math.floor(d / 10) % 10
local h = math.floor(d / 100)

local tDef = TENS[t]
local hDef = HUNDREDS[h]
local flags = if t > 0 then tDef[2] else hDef[2]

local uStr = ""
if u == 1 then
uStr = "un"
elseif u == 2 then
uStr = "duo"
elseif u == 3 then
uStr = if flags:find("S", 1, true) or flags:find("X", 1, true) then "tres" else "tre"
elseif u == 4 then
uStr = "quattuor"
elseif u == 5 then
uStr = "quin"
elseif u == 6 then
if flags:find("S", 1, true) then
uStr = "ses"
elseif flags:find("X", 1, true) then
uStr = "sex"
else
uStr = "se"
end
elseif u == 7 then
if flags:find("M", 1, true) then
uStr = "septem"
elseif flags:find("N", 1, true) then
uStr = "septen"
else
uStr = "septe"
end
elseif u == 8 then
uStr = "octo"
elseif u == 9 then
if flags:find("M", 1, true) then
uStr = "novem"
elseif flags:find("N", 1, true) then
uStr = "noven"
else
uStr = "nove"
end
end

local stem = uStr .. tDef[1] .. hDef[1]
local ultimo = stem:sub(-1)
if ultimo == "a" or ultimo == "i" then
stem = stem:sub(1, -2)
end
return stem
end

local function sufixoTriade(d: number, ultima: boolean): string
if d == 0 then return "Ni" end
if d < 10 then
return if ultima then SUF_SMALL[d] else SUF_HIGH[d]
end
local u = d % 10
local t = math.floor(d / 10) % 10
local h = math.floor(d / 100)
local base = SUF_U[u] .. SUF_T[t] .. SUF_H[h]
return if ultima then base else (base .. "i")
end

local function decomporTriades(n: number): { number }
local triades = {}
local rem = n
while rem > 0 do
table.insert(triades, 1, rem % 1000)
rem = math.floor(rem / 1000)
end
return triades
end

-- grupo = expoente / 3 (grupo 1 = 10^3 = K, grupo 2 = 10^6 = M, ..., grupo 3333 = 10^9999 = TiDTgTc)
function EscalaCW.Sufixo(grupo: number): string?
if type(grupo) ~= "number" or grupo < 0 or grupo % 1 ~= 0 or grupo >= 2 ^ 53 then
return nil
end
local emCache = cacheSufixo[grupo]
if emCache ~= nil then return emCache end

local n = grupo - 1
local res
if n < 1000 then
res = sufixoTriade(n, true)
else
local triades = decomporTriades(n)
local partes = table.create(#triades)
for i, d in triades do
partes[i] = sufixoTriade(d, i == #triades)
end
res = table.concat(partes)
end
cacheSufixo[grupo] = res
return res
end

function EscalaCW.NomePT(grupo: number): string?
if type(grupo) ~= "number" or grupo < 1 or grupo % 1 ~= 0 or grupo >= 2 ^ 53 then
return nil
end
local emCache = cacheNomePT[grupo]
if emCache ~= nil then return emCache end

local triades = decomporTriades(grupo - 1)
local partes = table.create(#triades)
for i, d in triades do
local stem = stemTriade(d, "pt")
partes[i] = if i < #triades then (stem .. "illi") else (stem .. "ilhão")
end
local res = table.concat(partes)
cacheNomePT[grupo] = res
return res
end

function EscalaCW.NomeEN(grupo: number): string?
if type(grupo) ~= "number" or grupo < 1 or grupo % 1 ~= 0 or grupo >= 2 ^ 53 then
return nil
end
local emCache = cacheNomeEN[grupo]
if emCache ~= nil then return emCache end

local triades = decomporTriades(grupo - 1)
local partes = table.create(#triades)
for i, d in triades do
local stem = stemTriade(d, "en")
partes[i] = if i < #triades then (stem .. "illi") else (stem .. "illion")
end
local res = table.concat(partes)
cacheNomeEN[grupo] = res
return res
end

local function garantirMapaSufixos()
if mapaSufixos then return mapaSufixos end
local mapa = { k = 3 }
-- Cobre até grupo 3340 (10^10020)
for grupo = 2, 3340 do
local suf = EscalaCW.Sufixo(grupo)
if suf then
mapa[string.lower(suf)] = grupo * 3
end
end
-- Atalhos convenientes para múltiplos exatos de mil (Mi = 10^3003, Bi = 10^6003, Ti = 10^9003, ...)
for d = 1, 9 do
local atalho = string.lower(SUF_HIGH[d])
if not mapa[atalho] then
mapa[atalho] = (d * 1000 + 1) * 3
end
end
mapaSufixos = mapa
return mapa
end

function EscalaCW.ExpoenteDoSufixo(sufixo: string): number?
if type(sufixo) ~= "string" or sufixo == "" then return nil end
return garantirMapaSufixos()[string.lower(sufixo)]
end

return EscalaCW