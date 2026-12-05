local RegrasCoop = require(game:GetService("ReplicatedStorage").Shared.RegrasCoop)
--[[
Módulo: PainelPecas (LPOO - Controlador Composto)
Responsabilidade:
Coordena a interação entre a janela de listagem (GradePecas) e a janela de detalhes (FichaPeca)
para o Inventário e a Loja, gerenciando seleção, duplo clique para posicionar, compra/venda
via rede e sincronização com os atributos replicados do jogador.
Princípios LPOO Aplicados:
- Composição: Compõe instâncias de GradePecas e FichaPeca.
- Encapsulamento: Comunica-se com GradePecas e FichaPeca exclusivamente por seus métodos
  públicos (:ObterModo(), :ObterRevisao(), :DefinirSaldo(), :DimensionarGrade(), :ObterConteudo(), :DimensionarRetrato()).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Catalogo = require(ReplicatedStorage.Shared.CatalogoMaquinas)
local InteiroGrande = require(ReplicatedStorage.Shared.InteiroGrande)
local DisponibilidadeLoja = require(ReplicatedStorage.Shared.DisponibilidadeLoja)
local AbreviarInteiro = require(script.Parent.FormatarNumero).Inteiro
local FichaMaquina = require(script.Parent.FichaMaquina)
local Efeitos = require(ReplicatedStorage.Shared.EfeitosUpgrades)
local GradePecas = require(script.Parent.GradePecas)
local Sons = require(script.Parent.SonsJogo)
local FichaPeca = require(script.Parent.FichaPeca)
local AnimacaoInterface = require(script.Parent.AnimacaoInterface)
local GerenciadorJanelas = require(script.Parent.GerenciadorJanelas)

local PainelPecas = {}
PainelPecas.__index = PainelPecas

--- Valida se a quantidade de peças no atributo do jogador é um inteiro não-negativo seguro.
local function quantidadeValida(quantidade)
return type(quantidade) == "number" and quantidade >= 0 and quantidade % 1 == 0 and quantidade < 2 ^ 53
end

--- Construtor da classe PainelPecas.
--- @param pai GuiObject -- ScreenGui ou contêiner principal da interface
--- @param aba string -- "Inventario" ou "Loja"
--- @param jogador Player -- Jogador local
--- @param construcao table -- Instância do ControladorConstrucao
--- @param rede table -- Canal Networker da Loja
--- @param recuoEsquerdo number? -- Deslocamento lateral dos botões do HUD
function PainelPecas.new(pai, aba, jogador, construcao, rede, recuoEsquerdo)
recuoEsquerdo = recuoEsquerdo or 0
local self = setmetatable({
Aba = aba,
_jogador = jogador,
_construcao = construcao,
_botoesPecas = {},
_acoes = {},
_destruido = false,
_conexoes = {},
_rede = rede,
_recuoEsquerdo = recuoEsquerdo,
}, PainelPecas)

local inventario = aba == "Inventario"
local conteinerJanelas = pai:FindFirstChild("EscalaConteudo") or pai

self._grupo = Instance.new("Frame")
self._grupo.Name = aba
self._grupo.AnchorPoint = Vector2.zero
self._grupo.Position = UDim2.new(0, 0, 0, 0)
self._grupo.Size = UDim2.fromScale(1, 1)
self._grupo.BackgroundTransparency = 1
self._grupo.Active = false
self._grupo.Parent = conteinerJanelas

self._ids = {}
for id, item in Catalogo do
if inventario or aba == "CatalogoADM" or not item.Obtencao then
table.insert(self._ids, id)
end
end
table.sort(self._ids, function(a, b)
return Catalogo[a].Nome < Catalogo[b].Nome
end)

-- Instancia a janela de GradePecas diretamente no contêiner compartilhado para ZIndex uniforme
self._grade = GradePecas.new(
conteinerJanelas,
self._ids,
ReplicatedStorage:WaitForChild("ModelosMaquinas"),
function(id) self:Selecionar(id) end,
function() construcao:AlternarAba(aba) end,
aba,
function() return construcao:AlternarFixacaoAba(aba) end
)
self._grade:DefinirAoMudarModo(function()
self:Atualizar()
end)
self._painelLista = self._grade:ObterInstancia()
self._textoVazio = self._grade:ObterTextoVazio()
for _, id in self._ids do
self._botoesPecas[id] = self._grade:ObterBotao(id)
end

local function executar(acao)
self._ultimoClique = nil
if acao == "Colocar" then
construcao:ColocarSelecionada(aba, true)
else
self:Negociar(acao)
end
end

-- Instancia a janela de FichaPeca
self._ficha = FichaPeca.new(
conteinerJanelas,
ReplicatedStorage:WaitForChild("ModelosMaquinas"),
executar,
function() construcao:FecharFicha(aba) end,
aba
)
self._painelFicha = self._ficha:ObterInstancia()
local campos = self._ficha:ObterCampos()
self._textoFicha, self._textoQuantidade = campos.Estatisticas, campos.Quantidade
self._textoResposta, self._acoes = campos.Resposta, campos.Acoes
self._textoResposta.Text = ""

local idJanelaLista = "Aba_" .. aba
local idJanelaFicha = "Ficha_" .. aba

-- Registra ambas as janelas no GerenciadorJanelas
GerenciadorJanelas.Registrar(idJanelaLista, self._painelLista, {
Jogador = jogador,
AlturaBarra = 42,
RecuoDireitoBarra = 100,
MinLargura = 210,
MinAltura = 260,
LarguraPadrao = 284,
AlturaPadrao = 500,
ObterPadrao = function(vp)
local l = math.clamp(math.floor(vp.X * 0.22), 256, 320)
local a = math.clamp(vp.Y - 140, 280, 520)
local x = if inventario then (16 + recuoEsquerdo) else (vp.X - l - 80)
local y = math.round((vp.Y - a) * 0.5)
return { X = x, Y = y, L = l, A = a }
end,
AoRedimensionar = function()
self._grade:DimensionarGrade()
end,
AoMoverOuRedimensionar = function()
if not GerenciadorJanelas.EstaCustomizada(idJanelaFicha) then
GerenciadorJanelas.Aplicar(idJanelaFicha)
end
end,
})

GerenciadorJanelas.Registrar(idJanelaFicha, self._painelFicha, {
Jogador = jogador,
AlturaBarra = 34,
RecuoDireitoBarra = 36,
MinLargura = 190,
MinAltura = 240,
LarguraPadrao = 268,
AlturaPadrao = 500,
ObterPadrao = function(vp)
local rectLista = GerenciadorJanelas.ObterRetangulo(idJanelaLista)
local l = math.clamp(math.floor(vp.X * 0.20), 236, 290)
local a = rectLista and rectLista.A or math.clamp(vp.Y - 140, 280, 520)
local y = rectLista and rectLista.Y or math.round((vp.Y - a) * 0.5)
local x
if rectLista then
x = if inventario then (rectLista.X + rectLista.L + 8) else (rectLista.X - l - 8)
else
x = if inventario then 380 else (vp.X - 640)
end
return { X = x, Y = y, L = l, A = a }
end,
AoRedimensionar = function()
self._ficha:DimensionarRetrato()
end,
})

self:Atualizar()
return self
end

--- Retorna o Frame da janela de listagem de peças.
--- @return Frame
function PainelPecas:ObterPainelLista()
return self._painelLista
end

--- Retorna o Frame da janela de ficha de detalhes da peça.
--- @return Frame
function PainelPecas:ObterPainelFicha()
return self._painelFicha
end

--- Processa o clique ou duplo clique sobre uma peça na grade.
--- @param id string -- Identificador da máquina no catálogo
function PainelPecas:Selecionar(id)
if self._destruido or self._negociando then return end
local naLoja = DisponibilidadeLoja(Catalogo[id], self._jogador:GetAttribute("Ascensoes"))
if self.Aba == "Loja" and not naLoja then return end
if self.Aba == "Inventario" and self._grade:ObterModo() ~= "Estoque"
and self._jogador:GetAttribute("Inventario_" .. id) == 0 and naLoja
then
self._ultimoClique = nil
self._construcao:SelecionarMaquina(id, "Loja")
return
end
local nav, agora = self._construcao.Navegacao, os.clock()
local filtro = self._grade:ObterRevisao()
local anterior = self._ultimoClique
local duplo = anterior and anterior.Id == id and (agora - anterior.Tempo) <= 0.45
and anterior.Revisao == nav.Revisao and anterior.Filtro == filtro
if duplo then
self._ultimoClique = nil
local selecaoAtual = self._construcao:ObterSelecao(self.Aba)
if selecaoAtual and selecaoAtual.MaquinaId == id and self._fichaValida then
self._construcao:ColocarSelecionada(self.Aba, true)
return
end
end
if not self._construcao:SelecionarMaquina(id, self.Aba) then return end
local apos = os.clock()
self._ultimoClique = not duplo and { Id = id, Tempo = apos, Revisao = nav.Revisao, Filtro = filtro } or nil
if duplo and self._fichaValida then
self._construcao:ColocarSelecionada(self.Aba, true)
end
end

--- Sincroniza a visibilidade, os contadores de estoque/plot e os detalhes da peça selecionada.
function PainelPecas:Atualizar()
if self._destruido then return end
local nav = self._construcao.Navegacao
local administrativo = self.Aba == "CatalogoADM"
local jogadorFicha = if administrativo then nil else self._jogador
local visivelLista = nav:Contem(self.Aba) and (not administrativo or self._jogador:GetAttribute("Administrador")==true)
local visivelFicha = visivelLista and nav:Contem("Ficha" .. self.Aba)
local inventario = self.Aba == "Inventario"
local direcaoAnim = if inventario then "Esquerda" else "Direita"

if visivelFicha and not GerenciadorJanelas.EstaCustomizada("Ficha_" .. self.Aba) then
GerenciadorJanelas.Aplicar("Ficha_" .. self.Aba)
end

local listaJaAberta = AnimacaoInterface.EstaVisivel(self._painelLista)
local fichaJaAberta = AnimacaoInterface.EstaVisivel(self._painelFicha)
if visivelLista and not listaJaAberta then
GerenciadorJanelas.TrazerParaFrente("Aba_" .. self.Aba)
end
if visivelFicha and not fichaJaAberta then
GerenciadorJanelas.TrazerParaFrente("Ficha_" .. self.Aba)
end
AnimacaoInterface.DefinirVisivel(self._painelLista, visivelLista, direcaoAnim)
AnimacaoInterface.DefinirVisivel(self._painelFicha, visivelFicha, direcaoAnim)
if not visivelLista then
self._gradeSuja = true
return
end

local selecao = self._construcao:ObterSelecao(self.Aba)
local mudouSelecao = (self._selecao and self._selecao.Id) ~= (selecao and selecao.Id)
if mudouSelecao or not visivelFicha then
self._textoResposta.Text = ""
end
if mudouSelecao and fichaJaAberta and visivelFicha then
AnimacaoInterface.TransicaoSubAba(self._ficha:ObterConteudo())
end
self._selecao = selecao

local resumo = self._jogador:GetAttribute("PecasNaPlot")
if resumo ~= self._resumoTexto then
self._resumoTexto, self._contagensPlot = resumo, nil
local ok, contagens = pcall(HttpService.JSONDecode, HttpService, resumo or "")
if ok and type(contagens) == "table" then
local valido = true
for id, n in contagens do
if not Catalogo[id] or not quantidadeValida(n) then valido = false; break end
end
if valido then self._contagensPlot = contagens end
end
end

local chaveDescricao = ""
for _, a in { "Extracao", "Fundicao", "Motores", "Cadencia", "Sinergia", "Calibracao", "Ressonancia", "MaestriaCraft" } do
chaveDescricao ..= tostring(self._jogador:GetAttribute("Upgrade_" .. a)) .. ":"
end
chaveDescricao ..= tostring(self._jogador:GetAttribute("VelocidadeMotores")) .. ":" .. tostring(self._jogador:GetAttribute("NotacaoNumerica")) .. ":" .. tostring(self._jogador.LocaleId)
local calibracao = Efeitos.Nivel(jogadorFicha, "Calibracao")

local mudouDescricao = chaveDescricao ~= self._chaveDescricao
local mudouItem = false
for _, id in self._ids do
local quantidade = if administrativo then nil else self._jogador:GetAttribute("Inventario_" .. id)
local pronto = administrativo or quantidadeValida(quantidade)
local selecionada = visivelFicha and selecao ~= nil and selecao.MaquinaId == id
if mudouDescricao then
local ok, descricao = pcall(FichaMaquina.Descrever, Catalogo[id], jogadorFicha)
self._grade:AtualizarDescricao(id, ok and descricao or "Descrição indisponível", calibracao)
end
if self._grade:AtualizarItem(
id, quantidade, pronto, selecionada, self._negociando,
self._contagensPlot and (self._contagensPlot[id] or 0)
) then
mudouItem = true
end
end
self._chaveDescricao = chaveDescricao
local saldoAtual = self._jogador:GetAttribute("Dinheiro")
local ascensoes = self._jogador:GetAttribute("Ascensoes")
local modoAtual = self._grade:ObterModo()
local revisaoGrade = self._grade:ObterRevisao()
local mudouSaldoNovas = (modoAtual == "Novas" and saldoAtual ~= self._ultimoSaldoGrade)
local precisaConcluir = self._gradeSuja ~= false
or mudouDescricao
or mudouItem
or mudouSaldoNovas
or ascensoes ~= self._ultimasAscensoesGrade
or modoAtual ~= self._ultimoModoGrade
or revisaoGrade ~= self._ultimaRevisaoGrade
self._grade:DefinirSaldo(saldoAtual, ascensoes)
if precisaConcluir then
self._gradeSuja = false
self._ultimoSaldoGrade = saldoAtual
self._ultimasAscensoesGrade = ascensoes
self._ultimoModoGrade = modoAtual
self._ultimaRevisaoGrade = revisaoGrade
self._grade:ConcluirAtualizacao()
end

self._fichaValida = false
local id = selecao and selecao.MaquinaId
local item = id and Catalogo[id]
local quantidade = if administrativo then nil else id and self._jogador:GetAttribute("Inventario_" .. id)
local pronto, copia = administrativo or quantidadeValida(quantidade), selecao and selecao.Copia ~= nil
self._configuracaoExibida = id and self._jogador:GetAttribute("ConfiguracaoInventario_" .. id)
local definicao
self._textoQuantidade.Text = quantidade == nil and "Inventário: carregando..."
or (pronto and ("No inventário: " .. AbreviarInteiro(quantidade)) or "Inventário indisponível")
if administrativo then
self._textoQuantidade.Text = "Colocação sem custo. Aponte para a plot de destino."
elseif id and self._contagensPlot then
self._textoQuantidade.Text ..= "\nNa plot: " .. AbreviarInteiro(self._contagensPlot[id] or 0)
end

if not item then
self._textoFicha.Text = "Selecione uma peça para ver suas características."
elseif not pronto then
self._textoFicha.Text = quantidade == nil and "Carregando informações..." or "Informações indisponíveis."
else
local sucesso, descricao = pcall(function()
definicao = self._construcao:ObterDefinicaoSelecionada(self.Aba)
return FichaMaquina.Descrever(definicao, jogadorFicha)
end)
self._fichaValida = sucesso
self._textoFicha.Text = sucesso and descricao or "Não foi possível ler a configuração desta peça."
end
if copia then
self._textoQuantidade.Text ..= "\nConfiguração copiada. Para vender, selecione uma unidade na lista."
end
local chave = self.Aba == "Inventario" and (copia and selecao.Copia.Modificacoes or self._configuracaoExibida) or nil
local retratoValido = self._ficha:Atualizar(
id, item and item.Nome, pronto and quantidade or nil,
copia, self._fichaValida and definicao or nil, chave
)
self._fichaValida = self._fichaValida and retratoValido

for acao, botao in self._acoes do
local disponivel = visivelFicha and item ~= nil and pronto and self._fichaValida and not self._negociando
if acao == "Colocar" then disponivel = disponivel and (administrativo or ((quantidade > 0 or copia) and RegrasCoop.JogadorPode(self._jogador, "Colocar"))) end
if acao == "Vender" then disponivel = disponivel and quantidade > 0 and not copia and not item.Obtencao and RegrasCoop.JogadorPode(self._jogador, "Vender") end
if acao == "Comprar" then disponivel = disponivel and DisponibilidadeLoja(item, ascensoes) and RegrasCoop.JogadorPode(self._jogador, "Comprar") end
botao:DefinirDisponivel(disponivel)
botao:ObterInstancia().Text = self._negociando == acao and (acao == "Comprar" and "Comprando..." or "Vendendo...")
or (item and acao ~= "Colocar" and item.Obtencao)
or (acao == "Colocar" and "Colocar" or (acao .. ": " .. (item and ("$" .. AbreviarInteiro(item.Preco)) or "—") .. (acao == "Vender" and " (100%)" or "")))
end
if self.Aba == "Loja" then
local saldoLoja = self._jogador:GetAttribute("Dinheiro")
local podePagar = if item and not item.Obtencao and InteiroGrande.eValido(saldoLoja) and InteiroGrande.eValido(item.Preco)
then not InteiroGrande.menor(saldoLoja, item.Preco)
else nil
self._ficha:DefinirPodeComprar(podePagar)
else
self._ficha:AtualizarDisponibilidade()
end
self._textoResposta.Visible = self._textoResposta.Text ~= ""
end

--- Executa uma transação de Compra ou Venda da peça selecionada junto ao servidor.
--- @param acao string -- "Comprar" ou "Vender"
--- @param confirmada boolean? -- Indica se já passou pelo modal de confirmação
function PainelPecas:Negociar(acao, confirmada)
local botao = self._acoes[acao]
if self._destruido or self._negociando or acao == "Colocar" or not botao or not botao:EstaDisponivel() then return end
if acao == "Vender" and not confirmada and self._construcao.Confirmacao then
return self._construcao.Confirmacao:Pedir("Venda", 1, function() self:Negociar(acao, true) end)
end
local selecao, configuracao = self._selecao, self._configuracaoExibida
self._negociando, self._textoResposta.Text = acao, ""
self:Atualizar()
local comunicou, sucesso, mensagem = pcall(function()
return self._rede:fetch(acao, selecao.MaquinaId, configuracao)
end)
if self._destruido then return end
self._negociando = nil
if comunicou and sucesso == true and type(mensagem) == "string" then
	if acao == "Comprar" then Sons.Tocar("Compra") elseif acao == "Vender" then Sons.Tocar("Venda") end
else
	Sons.Tocar("Recusa")
end
local atual = self._construcao:ObterSelecao(self.Aba)
if not atual or atual.Id ~= selecao.Id or not self._construcao.Navegacao:Contem("Ficha" .. self.Aba) then
self:Atualizar()
return
end
self._textoResposta.Text = not comunicou and "Não foi possível confirmar a operação."
or ((type(sucesso) ~= "boolean" or type(mensagem) ~= "string") and "Resposta inválida da loja." or mensagem)
self:Atualizar()
end

--- Libera conexões e destrói as instâncias de GradePecas e FichaPeca.
function PainelPecas:AtualizarSaldo()
if self._destruido or self.Aba ~= "Loja" then return end
local saldo = self._jogador:GetAttribute("Dinheiro")
local ascensoes = self._jogador:GetAttribute("Ascensoes")
self._grade:DefinirSaldo(saldo, ascensoes, self._jogador:GetAttribute("Reencarnacoes"))
local id = self._selecao and self._selecao.MaquinaId
local item = id and Catalogo[id]
local podePagar = if item and not item.Obtencao and InteiroGrande.eValido(saldo) and InteiroGrande.eValido(item.Preco)
then not InteiroGrande.menor(saldo, item.Preco)
else nil
self._ficha:DefinirPodeComprar(podePagar)
end

function PainelPecas:Destruir()
if self._destruido then return end
self._destruido = true
for _, c in self._conexoes do c:Disconnect() end
table.clear(self._conexoes)
self._grade:Destruir()
self._ficha:Destruir()
self._grupo:Destroy()
end

return PainelPecas
