local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbreviarInteiro = require(script.Parent.FormatarNumero).Inteiro
local Botao = require(script.Parent.Botao)
local MiniaturaPeca = require(script.Parent.MiniaturaPeca)
local Personalizacao = require(ReplicatedStorage.Shared.PersonalizacaoMaquina)
local Raridades = require(script.Parent.Raridades)
local FichaMaquina = require(script.Parent.FichaMaquina)

local LIMITE_CACHE_RETRATOS = 16

local FichaPeca = {}
FichaPeca.__index = FichaPeca

local function acabamento(objeto, raio, cor)
local canto = Instance.new("UICorner")
canto.CornerRadius, canto.Parent = UDim.new(0, raio), objeto
if cor then
local borda = Instance.new("UIStroke")
borda.Color, borda.Thickness, borda.Parent = cor, 1, objeto
return borda
end
end

local function texto(pai, nome, ordem, tamanho, negrito)
local label = Instance.new("TextLabel")
label.Name, label.Text, label.LayoutOrder = nome, "", ordem
label.Size, label.AutomaticSize = UDim2.new(1, 0, 0, 0), Enum.AutomaticSize.Y
label.BackgroundTransparency, label.TextWrapped = 1, true
label.Font = negrito and Enum.Font.SourceSansBold or Enum.Font.SourceSans
label.TextColor3, label.TextSize, label.Parent = Color3.fromRGB(238, 238, 245), tamanho, pai
return label
end

function FichaPeca.new(pai, modelos, aoAtivar, fechar, aba)
local administrativo = aba == "CatalogoADM"
local loja = aba == "Loja" or administrativo
local alturaRodape = 44
local self = setmetatable({
_modelos = modelos, _botoes = {}, _conexoes = {}, _loja = loja,
_cacheMiniaturas = {}, _ordemCache = {}, _tokenRetrato = 0,
_cor = if administrativo then Color3.fromRGB(112,198,255)
elseif loja then Color3.fromRGB(45,245,163) else Color3.fromRGB(255,78,153),
}, FichaPeca)
self._instancia = Instance.new("Frame")
self._instancia.Name, self._instancia.AnchorPoint = "Ficha", Vector2.new(loja and 0 or 1, 0)
self._instancia.Position, self._instancia.Size = UDim2.fromScale(loja and 0 or 1, 0), UDim2.new(0.5, -4, 1, 0)
self._instancia.BackgroundColor3, self._instancia.BorderSizePixel = Color3.fromRGB(22, 23, 29), 0
self._instancia.Active, self._instancia.Parent = true, pai
acabamento(self._instancia, 10, loja and Color3.fromRGB(48, 85, 72) or Color3.fromRGB(76, 57, 72))

local titulo = texto(self._instancia, "Titulo", 0, 13, true)
titulo.Text, titulo.TextColor3, titulo.TextXAlignment = "Detalhes da peça", self._cor, Enum.TextXAlignment.Left
titulo.Position, titulo.Size, titulo.AutomaticSize = UDim2.fromOffset(10, 5), UDim2.new(1, -46, 0, 24), Enum.AutomaticSize.None
local fecharBotao = self:_Botao(self._instancia, "Fechar", fechar)
local x = fecharBotao:ObterInstancia()
x.Position, x.Size, x.Text, x.TextSize = UDim2.new(1, -30, 0, 6), UDim2.fromOffset(22, 22), "×", 21
x.BackgroundColor3, x.TextColor3 = self._cor, Color3.fromRGB(22, 23, 29)
acabamento(x, 13)

self._rolagem = Instance.new("ScrollingFrame")
self._rolagem.Name, self._rolagem.Position, self._rolagem.Size = "Informacoes", UDim2.fromOffset(8, 34), UDim2.new(1, -16, 1, -alturaRodape - 40)
self._rolagem.BackgroundTransparency, self._rolagem.BorderSizePixel = 1, 0
self._rolagem.Active, self._rolagem.ScrollingDirection = true, Enum.ScrollingDirection.Y
self._rolagem.ScrollBarThickness, self._rolagem.ScrollBarImageColor3 = 4, loja and Color3.fromRGB(70, 132, 107) or Color3.fromRGB(119, 86, 111)
self._rolagem.CanvasSize, self._rolagem.Parent = UDim2.new(), self._instancia
self._conteudo = Instance.new("Frame")
self._conteudo.Name, self._conteudo.Size, self._conteudo.AutomaticSize = "Conteudo", UDim2.new(1, -8, 0, 0), Enum.AutomaticSize.Y
self._conteudo.Position = UDim2.fromOffset(0, 4)
self._conteudo.BackgroundTransparency, self._conteudo.Parent = 1, self._rolagem
local layout = Instance.new("UIListLayout")
layout.SortOrder, layout.HorizontalAlignment, layout.Padding = Enum.SortOrder.LayoutOrder, Enum.HorizontalAlignment.Center, UDim.new(0, 5)
layout.Parent = self._conteudo
table.insert(self._conexoes, layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
local esc = require(game:GetService("ReplicatedStorage").Shared.Configuracoes).Obter(game:GetService("Players").LocalPlayer, "EscalaInterface") or 1
self._rolagem.CanvasSize = UDim2.fromOffset(0, math.ceil(layout.AbsoluteContentSize.Y / esc) + 10)
end))

self._retrato = Instance.new("Frame")
self._retrato.Name, self._retrato.LayoutOrder, self._retrato.Size = "Retrato", 1, UDim2.fromOffset(80, 80)
self._retrato.BackgroundColor3, self._retrato.BorderSizePixel, self._retrato.Parent = Color3.fromRGB(42, 49, 69), 0, self._conteudo
self._retrato.ClipsDescendants = true
local borda = acabamento(self._retrato, 8, Color3.fromRGB(61, 228, 187))
borda.Thickness = 2
self._bordaRetrato = borda
Raridades.ColorirBorda(borda, Raridades.Estilos.Comum)
local gradiente = Instance.new("UIGradient")
gradiente.Color, gradiente.Rotation, gradiente.Parent = ColorSequence.new(Color3.fromRGB(109, 121, 183), Color3.fromRGB(43, 39, 66)), 90, self._retrato
self._quantidade = texto(self._retrato, "QuantidadeRetrato", 0, 14, true)
self._quantidade.AutomaticSize, self._quantidade.AnchorPoint = Enum.AutomaticSize.None, Vector2.new(1, 1)
self._quantidade.Position, self._quantidade.Size = UDim2.new(1, -5, 1, -3), UDim2.new(1, -10, 0, 22)
self._quantidade.TextXAlignment, self._quantidade.ZIndex = Enum.TextXAlignment.Right, self._retrato.ZIndex + 3
self._quantidade.TextStrokeColor3, self._quantidade.TextStrokeTransparency = Color3.new(0, 0, 0), 0.1
self._erroRetrato = texto(self._retrato, "ErroRetrato", 0, 14, true)
self._erroRetrato.Text, self._erroRetrato.Visible = "Prévia indisponível.", false
self._erroRetrato.Position, self._erroRetrato.Size, self._erroRetrato.ZIndex = UDim2.fromScale(0, 0.4), UDim2.fromScale(1, 0.4), self._retrato.ZIndex + 3
self._nome = texto(self._conteudo, "NomePeca", 2, 17, true)
self._raridade = texto(self._conteudo, "RaridadePeca", 3, 13, true)
self._raridade.Size, self._raridade.BackgroundTransparency = UDim2.new(1, 0, 0, 22), 0
self._raridade.BackgroundColor3, self._raridade.TextColor3 = Color3.new(1, 1, 1), Color3.fromRGB(11, 28, 30)
acabamento(self._raridade, 6)
self._faixaRaridade = Instance.new("UIGradient")
self._faixaRaridade.Color, self._faixaRaridade.Parent = Raridades.Estilos.Comum.Cores, self._raridade

local estatisticas = Instance.new("Frame")
self._quadroEstatisticas = estatisticas
estatisticas.Name, estatisticas.LayoutOrder = "QuadroEstatisticas", 4
estatisticas.Size, estatisticas.AutomaticSize = UDim2.new(1, 0, 0, 0), Enum.AutomaticSize.Y
estatisticas.BackgroundColor3, estatisticas.BorderSizePixel, estatisticas.Parent = Color3.fromRGB(15, 16, 21), 0, self._conteudo
acabamento(estatisticas, 7, Color3.fromRGB(49, 48, 59))
local padding = Instance.new("UIPadding")
padding.PaddingLeft, padding.PaddingRight, padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 6), UDim.new(0, 6)
padding.Parent = estatisticas
local lista = Instance.new("UIListLayout")
lista.SortOrder, lista.Padding, lista.Parent = Enum.SortOrder.LayoutOrder, UDim.new(0, 3), estatisticas
texto(estatisticas, "TituloEstatisticas", 1, 13, true).Text = "Estatísticas"
local descricao = texto(estatisticas, "Estatisticas", 2, 14, false)
descricao.TextXAlignment = Enum.TextXAlignment.Left
local quantidade = texto(self._conteudo, "Quantidade", 5, 13, false)
quantidade.TextColor3 = Color3.fromRGB(181, 184, 198)
local resposta = texto(self._conteudo, "Resposta", 6, 14, false)
resposta.TextColor3, resposta.Visible = Color3.fromRGB(255, 210, 143), false

local rodape = Instance.new("Frame")
rodape.Name, rodape.Position, rodape.Size = "Acoes", UDim2.new(0, 10, 1, -alturaRodape), UDim2.new(1, -20, 0, alturaRodape - 10)
rodape.BackgroundTransparency, rodape.Parent = 1, self._instancia
local acoes = {}
local nomesAcoes = if administrativo then {"Colocar"} elseif loja then {"Comprar"} else {"Colocar","Vender"}
for indice, acao in nomesAcoes do
acoes[acao] = self:_Botao(rodape, acao, function() aoAtivar(acao) end)
local b = acoes[acao]:ObterInstancia()
b.Position = UDim2.new((indice - 1) / #nomesAcoes, indice > 1 and 3 or 0, 0, 0)
b.Size = UDim2.new(1 / #nomesAcoes, #nomesAcoes > 1 and -3 or 0, 0, 32)
acabamento(b, 7)
end

self._campos = { Conteudo = self._conteudo, Estatisticas = descricao, Quantidade = quantidade, Resposta = resposta, Acoes = acoes }
table.insert(self._conexoes, self._conteudo:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() self:_DimensionarRetrato() end))
table.insert(self._conexoes, self._instancia:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() self:_DimensionarRetrato() end))
self:_DimensionarRetrato()
return self
end

function FichaPeca:_Botao(pai, nome, callback)
local b = Botao.new(pai, nome, callback)
local instancia = b:ObterInstancia()
instancia.Name, instancia.Text, instancia.Font = nome, nome, Enum.Font.SourceSansBold
instancia.BorderSizePixel, instancia.TextSize, instancia.TextWrapped, instancia.Selectable = 0, 15, true, true
b:DefinirDisponivel(true)
table.insert(self._botoes, b)
return b
end

function FichaPeca:_DimensionarRetrato()
if self._instancia:GetAttribute("AnimandoUI") then return end
local esc = require(game:GetService("ReplicatedStorage").Shared.Configuracoes).Obter(game:GetService("Players").LocalPlayer, "EscalaInterface") or 1
local altInterna = self._instancia.AbsoluteSize.Y / esc
local largInterna = self._instancia.AbsoluteSize.X / esc
local limiteAltura = math.clamp(math.floor(altInterna * 0.24), 48, 128)
local limiteLargura = math.max(48, math.floor(largInterna - 28))
local lado = math.min(limiteAltura, limiteLargura)
self._retrato.Size = UDim2.fromOffset(lado, lado)
end

function FichaPeca:_OcultarRetratoAtual()
if self._miniatura then
if self._miniaturaEmCache then
self._miniatura:DefinirVisivel(false)
else
self._miniatura:Destruir()
end
self._miniatura = nil
self._miniaturaEmCache = false
end
end

function FichaPeca:_GuardarNoCache(chaveCache, miniatura)
local existente = self._cacheMiniaturas[chaveCache]
if existente and existente ~= miniatura then
existente:Destruir()
end
self._cacheMiniaturas[chaveCache] = miniatura
local idx = table.find(self._ordemCache, chaveCache)
if idx then table.remove(self._ordemCache, idx) end
table.insert(self._ordemCache, chaveCache)
while #self._ordemCache > LIMITE_CACHE_RETRATOS do
local antigaChave = table.remove(self._ordemCache, 1)
local antiga = self._cacheMiniaturas[antigaChave]
if antiga and antiga ~= self._miniatura then
antiga:Destruir()
self._cacheMiniaturas[antigaChave] = nil
end
end
end

function FichaPeca:ObterInstancia() return self._instancia end
function FichaPeca:ObterCampos() return self._campos end

function FichaPeca:Atualizar(id, nome, quantidade, copia, definicao, chave)
if self._destruido then return false end
self._quadroEstatisticas.Visible = self._campos.Estatisticas.Text ~= ""
if self._loja then copia, chave = false, nil end
self._nome.Text = (nome or "Selecione uma peça") .. (copia and " (cópia)" or "")
self._quantidade.Text = self._loja and (definicao and FichaMaquina.RotuloCatalogo(definicao) or "…")
or (type(quantidade) == "number" and ("x" .. AbreviarInteiro(quantidade)) or "…")
self._campos.Quantidade.Visible = self._loja or copia or type(quantidade) ~= "number"
local raridade = Raridades.Obter(definicao)
self._raridade.Text, self._faixaRaridade.Color = raridade.Nome, raridade.Cores
Raridades.ColorirBorda(self._bordaRetrato, raridade)

if not self._instancia.Visible or self._instancia:GetAttribute("FechandoUI") then
self._tokenRetrato += 1
return true
end
if not id or not definicao then
self._tokenRetrato += 1
self:_OcultarRetratoAtual()
self._id, self._chave = nil, nil
self._erroRetrato.Visible = id ~= nil
return true
end
if self._id == id and self._chave == chave then
return not self._erroRetrato.Visible
end

self._tokenRetrato += 1
local tokenAtual = self._tokenRetrato
self:_OcultarRetratoAtual()
self._id, self._chave = id, chave

local okPers, personalizacao = pcall(function()
return if type(chave) == "table" then Personalizacao.new(chave) else Personalizacao.Decodificar(chave)
end)
if not okPers then
self._erroRetrato.Visible = true
return false
end

local podeCachear = type(chave) ~= "table"
local chaveCache = if podeCachear then (id .. "|" .. (chave or "")) else nil
if chaveCache and self._cacheMiniaturas[chaveCache] then
local emCache = self._cacheMiniaturas[chaveCache]
emCache:DefinirVisivel(true)
self._miniatura = emCache
self._miniaturaEmCache = true
local idx = table.find(self._ordemCache, chaveCache)
if idx then
table.remove(self._ordemCache, idx)
table.insert(self._ordemCache, chaveCache)
end
self._erroRetrato.Visible = false
return true
end

local modeloOriginal = self._modelos:FindFirstChild(id)
self._erroRetrato.Visible = false

-- Cria o ViewportFrame no próximo frame para não travar o clique nem a janela do duplo clique
task.defer(function()
if self._destruido or self._tokenRetrato ~= tokenAtual then return end
if not self._instancia.Visible or self._instancia:GetAttribute("FechandoUI") then return end
local modelo = modeloOriginal or self._modelos:WaitForChild(id, 5)
if self._destruido or self._tokenRetrato ~= tokenAtual then return end
if not modelo then
self._erroRetrato.Visible = true
return
end
local ok, miniatura = pcall(MiniaturaPeca.new, self._retrato, modelo, personalizacao)
if self._destruido or self._tokenRetrato ~= tokenAtual then
if ok and miniatura then miniatura:Destruir() end
return
end
if ok and miniatura then
self._miniatura = miniatura
self._miniaturaEmCache = podeCachear
if chaveCache then
self:_GuardarNoCache(chaveCache, miniatura)
end
self._erroRetrato.Visible = false
else
self._erroRetrato.Visible = true
end
end)

return modeloOriginal ~= nil
end

local COR_PRECO_PODE = Color3.fromRGB(92, 245, 148)
local COR_PRECO_NAO_PODE = Color3.fromRGB(255, 102, 102)

function FichaPeca:DefinirPodeComprar(podeComprar)
if self._destruido then return end
self._podeComprar = podeComprar
if self._loja and self._campos.Acoes.Comprar then
if podeComprar == true then
self._quantidade.TextColor3 = COR_PRECO_PODE
elseif podeComprar == false then
self._quantidade.TextColor3 = COR_PRECO_NAO_PODE
else
self._quantidade.TextColor3 = Color3.fromRGB(238, 238, 245)
end
end
self:AtualizarDisponibilidade()
end

function FichaPeca:AtualizarDisponibilidade()
for acao, botao in self._campos.Acoes do
local b = botao:ObterInstancia()
if acao == "Comprar" and b.Active and self._podeComprar == false then
b.BackgroundColor3 = Color3.fromRGB(78, 32, 38)
b.TextColor3 = Color3.fromRGB(255, 132, 132)
elseif acao == "Comprar" and b.Active and self._podeComprar == true then
b.BackgroundColor3 = self._cor
b.TextColor3 = Color3.fromRGB(11, 28, 30)
else
b.BackgroundColor3 = b.Active and (acao == "Vender" and Color3.fromRGB(57, 40, 54) or self._cor) or Color3.fromRGB(42, 43, 50)
b.TextColor3 = b.Active and (self._loja and Color3.fromRGB(11, 28, 30) or Color3.new(1, 1, 1)) or Color3.fromRGB(140, 141, 153)
end
end
end

function FichaPeca:Destruir()
if self._destruido then return end
self._destruido = true
self._tokenRetrato += 1
for _, conexao in self._conexoes do conexao:Disconnect() end
if self._miniatura and not self._miniaturaEmCache then
self._miniatura:Destruir()
end
for _, miniatura in self._cacheMiniaturas do
miniatura:Destruir()
end
table.clear(self._cacheMiniaturas)
table.clear(self._ordemCache)
for _, botao in self._botoes do botao:Destruir() end
self._instancia:Destroy()
end

function FichaPeca:ObterConteudo()
return self._conteudo
end

function FichaPeca:DimensionarRetrato()
self:_DimensionarRetrato()
end

return FichaPeca