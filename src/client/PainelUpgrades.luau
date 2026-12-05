local R = game:GetService("ReplicatedStorage")
local U = require(R.Shared.Upgrades)
local InteiroGrande = require(R.Shared.InteiroGrande)
local Config = require(R.Shared.Configuracoes)
local Abreviar = require(script.Parent.FormatarNumero).Inteiro
local Janela = require(script.Parent.PainelProgressao)
local Sons = require(script.Parent.SonsJogo)

local COR_PODE = Color3.fromRGB(92, 245, 148)
local COR_NAO_PODE = Color3.fromRGB(255, 118, 118)
local COR_NEUTRA = Color3.fromRGB(235, 238, 245)

local Painel = {}
Painel.__index = Painel

local function resumoEstado(item, nivel: number): string
local perm = if item.Permanente then " • Perm." else ""
if item.Id == "Expansao" then
local lado = U.TamanhosPlot[nivel + 1]
return string.format("%d × %d × %d blocos • Permanente", lado, lado, lado)
elseif item.Id == "Extracao" or item.Id == "Fundicao" then
return string.format("Nível %d/%d • ×%s%s", nivel, #item.Precos, U.Fator(nivel), perm)
elseif item.Id == "Motores" then
return string.format("Nível %d/%d • até %d%%", nivel, #item.Precos, 100 + nivel * U.PercentualVelocidadePorNivel)
elseif item.Id == "Cadencia" then
return string.format("Nível %d/%d • -%d%% tempo", nivel, #item.Precos, nivel * U.PercentualCadenciaPorNivel)
elseif item.Id == "Sinergia" then
return string.format("Nível %d/%d • +%d%%/novo mod", nivel, #item.Precos, nivel * U.PercentualSinergiaPorNivel)
elseif item.Id == "Calibracao" then
return string.format("Nível %d/%d • +%d%% usos / +%d%% mult", nivel, #item.Precos, nivel * U.PercentualCalibracaoUsosPorNivel, nivel * U.PercentualCalibracaoMultPorNivel)
elseif item.Id == "CapitalInicial" then
local cap = U.CapitalInicial(nivel)
return string.format("Nível %d/%d • %s%s", nivel, #item.Precos, if cap == "0" then "$0" else ("$" .. Abreviar(cap)), perm)
elseif item.Id == "Ressonancia" then
return string.format("Nível %d/%d • +%d%%/cópia%s", nivel, #item.Precos, nivel * U.PercentualRessonanciaPorNivel, perm)
elseif item.Id == "MaestriaCraft" then
return string.format("Nível %d/%d • ×%s / +%d%%%s", nivel, #item.Precos, U.Fator(nivel), nivel * U.PercentualCraftModPorNivel, perm)
end
return string.format("Nível %d/%d • +%d%%%s", nivel, #item.Precos, nivel * U.PercentualPorNivel, perm)
end

function Painel.new(pai, jogador, nav, rede)
local janela = Janela.new(pai, nav, "Upgrades", "Upgrades", "U", nil, 500, jogador)
local conteudo = janela:ObterConteudo()

local self = setmetatable({
_janela = janela,
_grupo = janela:ObterInstancia(),
_jogador = jogador,
_rede = rede,
_linhas = {},
_conexoes = {},
}, Painel)

for _, item in U.Itens do
local titulo = janela:Texto(conteudo, item.Id, item.Nome, UDim2.new(), UDim2.new(1, -8, 0, 22), 16, true)
local desc = janela:Texto(conteudo, "Descricao_" .. item.Id, item.Descricao, UDim2.new(), UDim2.new(1, -8, 0, 32), 13)
local estado = janela:Texto(conteudo, "Estado_" .. item.Id, "", UDim2.new(), UDim2.new(0.48, -4, 0, 32), 13)
local botao = janela:Botao(conteudo, "Comprar_" .. item.Id, UDim2.new(), UDim2.new(0.52, -8, 0, 32), function()
self:Comprar(item.Id)
end)
botao:ObterInstancia().TextSize = 13
self._linhas[item.Id] = { Titulo = titulo, Descricao = desc, Estado = estado, Botao = botao }
end

self._velocidade = janela:Botao(conteudo, "Velocidade", UDim2.new(), UDim2.new(1, -8, 0, 34), function()
local maximo = jogador:GetAttribute("Upgrade_Motores") or 0
self:_Enviar("Velocidade", ((jogador:GetAttribute("VelocidadeMotores") or 0) + 1) % (maximo + 1))
end)
self._resposta = janela:Texto(conteudo, "Resposta", "", UDim2.new(), UDim2.new(1, -8, 0, 36), 14)

local atributos = { "Dinheiro", "Vidas", "Reencarnacoes", "VelocidadeMotores", "NotacaoNumerica" }
for _, item in U.Itens do table.insert(atributos, "Upgrade_" .. item.Id) end
for _, id in atributos do
table.insert(self._conexoes, jogador:GetAttributeChangedSignal(id):Connect(function()
self:Atualizar()
end))
end
table.insert(self._conexoes, jogador:GetAttributeChangedSignal("EscalaInterface"):Connect(function()
self:_Layout()
end))
table.insert(self._conexoes, conteudo:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
self:_Layout()
end))

self:_Layout()
self:Atualizar()
return self
end

function Painel:_Layout()
if self._grupo:GetAttribute("AnimandoUI") then return end
local conteudo = self._janela:ObterConteudo()
local escala = Config.Obter(self._jogador, "EscalaInterface") or 1
local larguraUtil = math.max(200, math.floor(conteudo.AbsoluteSize.X / escala) - 10)
local colunas = math.clamp(math.floor((larguraUtil + 12) / 290), 1, 3)
local largCol = math.floor((larguraUtil - (colunas - 1) * 12) / colunas)
local altItem = 98

for i, item in U.Itens do
local col = (i - 1) % colunas
local lin = math.floor((i - 1) / colunas)
local x = col * (largCol + 12)
local y = lin * altItem
local l = self._linhas[item.Id]
l.Titulo.Position, l.Titulo.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(largCol, 22)
l.Descricao.Position, l.Descricao.Size = UDim2.fromOffset(x, y + 22), UDim2.fromOffset(largCol, 32)
local largEstado = math.floor(largCol * 0.48)
l.Estado.Position, l.Estado.Size = UDim2.fromOffset(x, y + 56), UDim2.fromOffset(largEstado - 4, 32)
local b = l.Botao:ObterInstancia()
b.Position, b.Size = UDim2.fromOffset(x + largEstado, y + 56), UDim2.fromOffset(largCol - largEstado, 32)
end

local linhas = math.ceil(#U.Itens / colunas)
local yFim = linhas * altItem + 4
local instVel = self._velocidade:ObterInstancia()
instVel.Position, instVel.Size = UDim2.fromOffset(0, yFim), UDim2.fromOffset(larguraUtil, 34)
self._resposta.Position, self._resposta.Size = UDim2.fromOffset(0, yFim + 38), UDim2.fromOffset(larguraUtil, 36)
conteudo.CanvasSize = UDim2.fromOffset(0, yFim + 78)
end

function Painel:Comprar(id)
return self:_Enviar("Comprar", id, self._jogador:GetAttribute("Upgrade_" .. id), self._jogador:GetAttribute("Reencarnacoes"))
end

function Painel:_Enviar(metodo, ...)
if self._enviando or self._destruido then return end
self._enviando = true
self:Atualizar()
local ok, sucesso, msg = pcall(self._rede.fetch, self._rede, metodo, ...)
if self._destruido then return end
self._enviando = false
if metodo == "Comprar" then
Sons.Tocar(if ok and sucesso == true and type(msg) == "string" then "Compra" else "Recusa")
end
self._resposta.Text = ok and type(msg) == "string" and msg or "Falha de comunicação. Tente novamente."
self:Atualizar()
return ok and sucesso
end

function Painel:Atualizar()
if self._destruido then return end
self._janela:Atualizar()
local saldo = self._jogador:GetAttribute("Dinheiro")
local saldoValido = InteiroGrande.eValido(saldo)
local reenc = self._jogador:GetAttribute("Reencarnacoes") or 0

for id, linha in self._linhas do
local nivelAttr = self._jogador:GetAttribute("Upgrade_" .. id)
local item = U.Item(id)
local pronto = U.Valido(nivelAttr, id)
local nivel = if pronto then nivelAttr else 0
local noMaximo = nivel >= #item.Precos
local reqRen = if noMaximo then 0 else U.RenascimentosNecessarios(item, nivel + 1)
local liberado = noMaximo or reenc >= reqRen

linha.Estado.Text = resumoEstado(item, nivel)
linha.Botao:DefinirDisponivel(pronto and liberado and not noMaximo and not self._enviando)

local texto
local corTexto = COR_NEUTRA
if self._enviando then
texto = "Aguarde..."
elseif not pronto then
texto = "Carregando..."
elseif noMaximo then
texto = "Nível máximo"
elseif not liberado then
texto = "Requer " .. reqRen .. " renascimento(s)"
else
local preco = item.Precos[nivel + 1]
if saldoValido then
corTexto = if not InteiroGrande.menor(saldo, preco) then COR_PODE else COR_NAO_PODE
end
if id == "Expansao" then
local proximo = U.TamanhosPlot[nivel + 2]
texto = "Expandir: " .. proximo .. "³ • $" .. Abreviar(preco)
else
texto = "Comprar • $" .. Abreviar(preco)
end
end
local instB = linha.Botao:ObterInstancia()
instB.Text = texto
instB.TextColor3 = corTexto
end

self._velocidade:DefinirDisponivel(not self._enviando and (self._jogador:GetAttribute("Upgrade_Motores") or 0) > 0)
self._velocidade:ObterInstancia().Text = "Velocidade das esteiras: " .. (100 + (self._jogador:GetAttribute("VelocidadeMotores") or 0) * U.PercentualVelocidadePorNivel) .. "% • alternar"
end

function Painel:Destruir()
self._destruido = true
for _, c in self._conexoes do c:Disconnect() end
table.clear(self._conexoes)
self._janela:Destruir()
end

return Painel