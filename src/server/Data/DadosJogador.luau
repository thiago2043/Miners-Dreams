--[[
Módulo: DadosJogador (LPOO - Entidade de Domínio e Persistência)
Responsabilidade:
Encapsula o perfil de dados (ProfileStore) de um único jogador conectado,
gerenciando saldo monetário (InteiroGrande), inventário de máquinas, peças colocadas
na plot, blueprints, upgrades, renascimentos, configurações, atalhos e layout de janelas.
]]

-- Concentra saldo, estoque e construcoes de uma sessao ativa; os atributos do jogador publicam esses dados
-- para a interface.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")
local InteiroGrande = require(ServerScriptService:WaitForChild("InteiroGrande"))
local CatalogoMaquinas = require(ReplicatedStorage.Shared.CatalogoMaquinas)
local DisponibilidadeLoja = require(ReplicatedStorage.Shared.DisponibilidadeLoja)
local Configuracoes = require(ReplicatedStorage.Shared.Configuracoes)
local Beta = require(ReplicatedStorage.Shared.RecompensasBeta)
local PrimeiraFabrica = require(ReplicatedStorage.Shared.PrimeiraFabrica)
local Upgrades = require(ReplicatedStorage.Shared.Upgrades)
local AbreviarInteiro = require(ReplicatedStorage.Shared.AbreviarInteiro)
local Limites = require(ReplicatedStorage.Shared.LimitesConstrucao)
local Classificacao = require(ReplicatedStorage.Shared.Classificacao)
local PersonalizacaoMaquina = require(ReplicatedStorage.Shared.PersonalizacaoMaquina)
local RegraReencarnacao = require(ReplicatedStorage.Shared.RegraReencarnacao)
local RegraAscensao = require(ReplicatedStorage.Shared.RegraAscensao)
local ReinicioProgresso = require(script.Parent.ReinicioProgresso)
local PremiosRenascimento = require(script.Parent.PremiosRenascimento)
local PremiosAscensao = require(script.Parent.PremiosAscensao)
local Template = require(script.Parent.Template)
local regraReencarnacao = RegraReencarnacao.new()
local reinicioReencarnacao = ReinicioProgresso.new(Template, { "Blueprints", "AutoBlueprintAtivo", "RecompensasReencarnacao", "ExpansaoPlot", "Recordes", "Monitoramento", "NomeJogador", "GeracaoProgresso", "Configuracoes", "Atalhos", "Janelas", "Tutorial", "Ascensoes", "Transicoes", "RecompensasAscensao", "Coop" })
local reinicioAscensao = ReinicioProgresso.new(Template, { "NomeJogador", "RecompensasAscensao", "Coop" })
local reinicioTotal = ReinicioProgresso.new(Template,{})
local Historico=require(script.Parent.Parent.HistoricoProgresso)

local DadosJogador = {}
DadosJogador.__index = DadosJogador

-- Reconhece contagens inteiras nao negativas abaixo de 2^53, onde o number mantem precisao de unidade. Devolve
-- um booleano; quantidades de pecas usam esse limite, enquanto dinheiro usa texto decimal.
local function quantidadeValida(quantidade)
	return type(quantidade) == "number" and quantidade >= 0
		and quantidade % 1 == 0 and quantidade < 2 ^ 53
end

-- Associa um jogador a uma sessao ja aberta pelo ProfileStore e devolve o objeto de operacoes sobre seus
-- dados. Nao inicia outra sessao nem cria um perfil vazio.
function DadosJogador.new(jogador, perfil)
	-- O objeto guarda quem recebe os atributos e qual perfil deve ser alterado. Os metodos compartilham essa
	-- sessao; criar o objeto nao faz uma copia nem abre outra sessao.
	return setmetatable({ _jogador = jogador, _perfil = perfil, _ganhos = "0", _recebido="0", _amostrasGanhos={}, _verificarAutoBlueprintDinheiro=true }, DadosJogador)
end

-- Consulta IsActive do perfil antes de permitir alteracoes de jogo. A sessao pode terminar enquanto o jogador
-- ainda existe localmente.
function DadosJogador:EstaAtivo()
	return self._perfil:IsActive() and not self._suspenso
end

-- Devolve Dinheiro do perfil como string decimal. O saldo nao e convertido para number, preservando a
-- aritmetica inteira existente.
function DadosJogador:ObterSaldo()
	return self._perfil.Data.Dinheiro
end

-- Consulta o estoque do identificador recebido e devolve sua quantidade valida ou nil. Zero e um estoque
-- valido; em Luau, zero nao equivale a false como numa condicao de C++.
function DadosJogador:ObterQuantidade(maquinaId)
	local inventario = self._perfil.Data.Inventory
	local quantidade = type(inventario) == "table" and inventario[maquinaId]
	return quantidadeValida(quantidade) and quantidade or nil
end

-- Devolve uma copia da lista de construcoes, mas conserva as referencias dos registros internos. Os chamadores
-- devem trata-los como leitura; essa identidade e usada para localizar a unidade ao recolher.
function DadosJogador:ObterConstrucoes()
	local registros = self._perfil.Data.MaquinasColocadas
	-- A lista e uma copia; os registros conservam sua identidade para o recolhimento.
	return type(registros) == "table" and table.clone(registros) or nil
end

-- Devolve uma copia da lista de blueprints para que o servico valide e publique metadados sem substituir a lista do perfil.
function DadosJogador:ObterBlueprints()
	if not self:EstaAtivo() then return nil end
	local blueprints = self._perfil.Data.Blueprints
	return type(blueprints) == "table" and table.clone(blueprints) or nil
end

-- Acrescenta um blueprint ja validado pelo servico ao perfil ativo, preservando todos os registros anteriores.
function DadosJogador:AdicionarBlueprint(blueprint)
	if not self:EstaAtivo() or type(blueprint) ~= "table" then
		return false, "Dados ou blueprint invalidos."
	end
	local blueprints = self._perfil.Data.Blueprints
	if type(blueprints) ~= "table" or type(blueprint.Id) ~= "string"
		or type(blueprint.Nome) ~= "string" or type(blueprint.Pecas) ~= "table"
		or #blueprint.Pecas < 1 or #blueprint.Pecas > Limites.PecasPorGrupo
	then
		return false, "Blueprint invalido."
	end
	for _, existente in blueprints do
		if type(existente) == "table" and existente.Id == blueprint.Id then
			return false, "Esse blueprint ja existe."
		end
	end
table.insert(blueprints, blueprint)
  return true, "Blueprint salvo."
end

--- Método público LPOO (DadosJogador:AtualizarBlueprint).
function DadosJogador:AtualizarBlueprint(id, nome, pecas)
  if not self:EstaAtivo() or type(id) ~= "string" then
    return false, "Dados ou blueprint invalidos."
  end
  local blueprints = self._perfil.Data.Blueprints
  if type(blueprints) ~= "table" then return false, "Blueprints indisponiveis." end
  local alvo
  for _, existente in blueprints do
    if type(existente) == "table" and existente.Id == id then alvo = existente; break end
  end
  if not alvo then return false, "Esse blueprint nao existe." end
  if nome ~= nil then
    if type(nome) ~= "string" or #nome < 1 then return false, "Nome de blueprint invalido." end
    alvo.Nome = nome
  end
  if pecas ~= nil then
    if type(pecas) ~= "table" or #pecas < 1 or #pecas > Limites.PecasPorGrupo then
      return false, "Pecas de blueprint invalidas."
    end
    alvo.Pecas = pecas
    if alvo.ModoAutoDinheiro == "Custo" and self.CalcularCustoBlueprint then
      local novoCusto = self:CalcularCustoBlueprint(alvo)
      alvo.AutoDinheiro = if novoCusto ~= "0" then novoCusto else nil
      if not alvo.AutoDinheiro then alvo.ModoAutoDinheiro = nil end
    end
  end
  return true, "Blueprint atualizado.", alvo
end

--- Método público LPOO (DadosJogador:RemoverBlueprint).
function DadosJogador:RemoverBlueprint(id)
  if not self:EstaAtivo() or type(id) ~= "string" then
    return false, "Dados ou blueprint invalidos."
  end
  local blueprints = self._perfil.Data.Blueprints
  if type(blueprints) ~= "table" then return false, "Blueprints indisponiveis." end
  for indice, existente in blueprints do
    if type(existente) == "table" and existente.Id == id then
      table.remove(blueprints, indice)
      return true, "Blueprint deletado."
    end
  end
  return false, "Esse blueprint nao existe."
end

--- Método público LPOO (DadosJogador:MoverBlueprint).
function DadosJogador:MoverBlueprint(id, deslocamento)
  if not self:EstaAtivo() or type(id) ~= "string"
    or type(deslocamento) ~= "number" or deslocamento % 1 ~= 0 or deslocamento == 0
  then
    return false, "Pedido invalido."
  end
  local blueprints = self._perfil.Data.Blueprints
  if type(blueprints) ~= "table" then return false, "Blueprints indisponiveis." end
  local indiceAtual
  for indice, existente in blueprints do
    if type(existente) == "table" and existente.Id == id then indiceAtual = indice; break end
  end
  if not indiceAtual then return false, "Esse blueprint nao existe." end
  local novoIndice = math.clamp(indiceAtual + deslocamento, 1, #blueprints)
  if novoIndice == indiceAtual then return false, "O blueprint ja esta nessa posicao." end
  local item = table.remove(blueprints, indiceAtual)
  table.insert(blueprints, novoIndice, item)
  return true, "Sequencia atualizada."
end

-- Consulta as personalizacoes daquele tipo de peca e confere se cabem na quantidade total. A diferenca entre
-- quantidade e numero de variantes representa as unidades comuns.
function DadosJogador:_ObterVariantes(maquinaId)
	local todas = self._perfil.Data.InventarioPersonalizado
	-- Inventory conta todas as unidades. InventarioPersonalizado lista apenas as diferentes do padrao;
	-- quantidade menos numero de variantes informa quantas unidades comuns existem.
	local variantes = todas and todas[maquinaId] or {}
	assert(type(variantes) == "table" and #variantes <= (self:ObterQuantidade(maquinaId) or 0), "Inventario personalizado invalido.")
	return variantes
end

-- Escolhe primeiro uma unidade comum, quando existe; caso contrario, usa a primeira variante personalizada.
-- Devolve uma copia dos dados escolhidos para que a ficha e a previa apresentem a unidade disponivel.
function DadosJogador:ObterModificacoesInventario(maquinaId)
	local variantes = self:_ObterVariantes(maquinaId)
	if (self:ObterQuantidade(maquinaId) or 0) > #variantes then return {} end
	return PersonalizacaoMaquina.new(variantes[1]):ObterDados()
end

-- Atualiza os atributos replicados usados pelo cliente para quantidade e configuracao deste tipo. A
-- configuracao e escrita antes da quantidade para que a troca de estoque ja tenha sua definicao correspondente
-- publicada.
function DadosJogador:_PublicarInventario(maquinaId, configuracao)
	local quantidade = self:ObterQuantidade(maquinaId)
	configuracao = configuracao or PersonalizacaoMaquina.new(self:ObterModificacoesInventario(maquinaId)):Codificar()
	self:_PublicarAtributoProgresso("ConfiguracaoInventario_" .. maquinaId, configuracao)
	self:_PublicarAtributoProgresso("Inventario_" .. maquinaId, quantidade)
end

-- Substitui a lista de personalizacoes de um tipo dentro do perfil, criando o dicionario quando ainda nao
-- existe. A quantidade total e atualizada separadamente pela operacao de compra, venda ou construcao.
function DadosJogador:_GravarVariantes(maquinaId, variantes)
	local dados = self._perfil.Data
	dados.InventarioPersonalizado = dados.InventarioPersonalizado or {}
	dados.InventarioPersonalizado[maquinaId] = variantes
end

-- Resumo derivado dos registros, sem depender das instancias que podem estar ocultas durante um movimento.
function DadosJogador:PublicarResumoPlot()
	local registros=self._perfil.Data.MaquinasColocadas
	if type(registros)~="table" then self:_PublicarAtributoProgresso("PecasNaPlot",nil); return end
	local contagens={}
	for _,registro in registros do
		local id=type(registro)=="table" and registro.MaquinaId
		if id and CatalogoMaquinas[id] then contagens[id]=(contagens[id] or 0)+1 end
	end
	self:_PublicarAtributoProgresso("PecasNaPlot",game:GetService("HttpService"):JSONEncode(contagens))
end

-- Publica os dados replicados depois do carregamento ou de uma alteracao completa de progresso.
function DadosJogador:Sincronizar()
	self:RegistrarRecorde("Vidas", string.format("%.0f", self._perfil.Data.Vidas or 1))
	self:RegistrarRecorde("Dinheiro", self:ObterSaldo())
	self._jogador:SetAttribute("MarcoDinheiroE308", (self._perfil.Data.Ascensoes or 0) > 0 or Beta.AtingiuE308((self._perfil.Data.Recordes or {}).Dinheiro))
	for _,item in Upgrades.Itens do self:_PublicarAtributoProgresso("Upgrade_"..item.Id,self:ObterUpgrade(item.Id)) end
	self:_PublicarAtributoProgresso("VelocidadeMotores",self:ObterVelocidadeMotores())
	self:_PublicarAtributoProgresso("Dinheiro", self:ObterSaldo())
	-- Perfis antigos recebem os campos por Reconcile; os valores iniciais tambem permitem consultar dados legados.
	self:_PublicarAtributoProgresso("Reencarnacoes", self._perfil.Data.Reencarnacoes or 0)
	self:_PublicarAtributoProgresso("Vidas", self._perfil.Data.Vidas or 1)
	self:_PublicarAtributoProgresso("Ascensoes", self._perfil.Data.Ascensoes or 0)
	self:_PublicarAtributoProgresso("Transicoes", self._perfil.Data.Transicoes or 0)
	self:_PublicarAtributoProgresso("GeracaoProgresso", self._perfil.Data.GeracaoProgresso or 0)
	self:_PublicarAtributoProgresso("AutoBlueprintAtivo", self._perfil.Data.AutoBlueprintAtivo ~= false)
	self:SincronizarTutorial()
for maquinaId in CatalogoMaquinas do
    self:_PublicarInventario(maquinaId)
  end
  self:_SincronizarConfiguracoes()
  self:PublicarResumoPlot()
  self:PublicarRecebimentos()
end

function DadosJogador:SincronizarTutorial()
	local dados = self._perfil.Data
	local tutorial = dados.Tutorial
	if type(tutorial) ~= "table" then tutorial = {Modo = "Convite", Etapa = 0}; dados.Tutorial = tutorial end
	if type(tutorial.Etapa) ~= "number" then tutorial.Etapa = PrimeiraFabrica.Etapas.Venda end
	if tutorial.Modo ~= "Convite" and tutorial.Modo ~= "Ativo" and tutorial.Modo ~= "Pulado" then tutorial.Modo = "Convite" end
	-- Os marcos 2 a 4 dos perfis antigos já vinham depois da primeira venda com modificador.
	if (dados.Reencarnacoes or 0) > 0 or tutorial.Etapa > PrimeiraFabrica.Etapas.Modificador then
		tutorial.Etapa = PrimeiraFabrica.Etapas.Concluido
		if tutorial.Modo == "Convite" then tutorial.Modo = "Pulado" end
	end
	self._jogador:SetAttribute("TutorialEtapa", tutorial.Etapa)
	self._jogador:SetAttribute("TutorialModo", tutorial.Modo)
	if tutorial.Modo ~= "Ativo" or tutorial.Etapa ~= PrimeiraFabrica.Etapas.Venda then self._jogador:SetAttribute("TutorialQueda", nil) end
end

function DadosJogador:DefinirTutorial(acao)
	if not self:EstaAtivo() or (acao ~= "Ativo" and acao ~= "Pulado") then return false end
	if type(self._perfil.Data.Tutorial) ~= "table" then self:SincronizarTutorial() end
	local tutorial = self._perfil.Data.Tutorial
	if tutorial.Modo ~= acao then
		tutorial.Modo = acao
		self._jogador:SetAttribute("TutorialModo", acao)
		if acao == "Pulado" then self._jogador:SetAttribute("TutorialQueda", nil) end
	end
	return true
end

function DadosJogador:RegistrarVendaTutorial(valor, modificado)
	local tutorial = self._perfil.Data.Tutorial
	if not tutorial or tutorial.Etapa >= PrimeiraFabrica.Etapas.Concluido then return end
	if valor == "0" then return end
	local etapa = if modificado then PrimeiraFabrica.Etapas.Concluido else PrimeiraFabrica.Etapas.Modificador
	if etapa <= tutorial.Etapa then return end
	tutorial.Etapa = etapa
	self._jogador:SetAttribute("TutorialEtapa", etapa)
	self._jogador:SetAttribute("TutorialQueda", nil)
end

function DadosJogador:RegistrarQuedaTutorial(posicao)
	local tutorial = self._perfil.Data.Tutorial
	if not tutorial or tutorial.Etapa ~= PrimeiraFabrica.Etapas.Venda
		or tutorial.Modo ~= "Ativo" or (self._proximaQuedaTutorial or 0) > os.clock() then return end
	self._proximaQuedaTutorial = os.clock() + 8
	self._jogador:SetAttribute("TutorialQueda", posicao)
end

--- Método auxiliar privado (DadosJogador:_SincronizarConfiguracoes) encapsulado na classe.
function DadosJogador:_SincronizarConfiguracoes()
  local dados = self._perfil.Data
  local opcoesSalvas = type(dados.Configuracoes) == "table" and dados.Configuracoes or {}
  dados.Configuracoes = opcoesSalvas
  for _, opcao in Configuracoes.Opcoes do
    local normalizado = Configuracoes.NormalizarOpcao(opcao.Id, opcoesSalvas[opcao.Id])
    if normalizado == nil then
      opcoesSalvas[opcao.Id] = nil
      normalizado = opcao.Padrao
    elseif normalizado == opcao.Padrao then
      opcoesSalvas[opcao.Id] = nil
    else
      opcoesSalvas[opcao.Id] = normalizado
    end
    self._jogador:SetAttribute(opcao.Id, normalizado)
  end

  local atalhosSalvos = type(dados.Atalhos) == "table" and dados.Atalhos or {}
  dados.Atalhos = atalhosSalvos
  local propostos, usados, colisao = {}, {}, false
  for _, acao in Configuracoes.Atalhos do
    local original, padrao = acao[1], acao[3] or acao[1]
    local salvo = atalhosSalvos[original]
    local tecla = if Configuracoes.FormatoTeclaValido(original, salvo) then salvo else padrao
    propostos[original] = tecla
    if usados[tecla] then colisao = true else usados[tecla] = original end
  end
for _, acao in Configuracoes.Atalhos do
    local original, padrao = acao[1], acao[3] or acao[1]
    local tecla = if colisao then padrao else propostos[original]
    atalhosSalvos[original] = if tecla ~= padrao then tecla else nil
    self._jogador:SetAttribute("Atalho_" .. original, tecla)
  end

  local janelasSalvas = type(dados.Janelas) == "table" and dados.Janelas or {}
  dados.Janelas = janelasSalvas
  local janelasLimpas = {}
  for idJanela, rect in janelasSalvas do
    if type(idJanela) == "string" and #idJanela <= 40 and type(rect) == "table"
      and type(rect.X) == "number" and type(rect.Y) == "number"
      and type(rect.L) == "number" and type(rect.A) == "number"
    then
      janelasLimpas[idJanela] = {
        X = math.round(rect.X),
        Y = math.round(rect.Y),
        L = math.clamp(math.round(rect.L), 140, 3840),
        A = math.clamp(math.round(rect.A), 120, 2160),
      }
    end
  end
  dados.Janelas = janelasLimpas
  self._jogador:SetAttribute("LayoutJanelas", game:GetService("HttpService"):JSONEncode(janelasLimpas))
end

--- Método público LPOO (DadosJogador:DefinirJanela).
function DadosJogador:DefinirJanela(id, rect)
  if not self:EstaAtivo() then return false, "Dados ainda nao estao disponiveis." end
  if type(id) ~= "string" or #id == 0 or #id > 40 then return false, "Janela invalida." end
  local janelasSalvas = type(self._perfil.Data.Janelas) == "table" and self._perfil.Data.Janelas or {}
  self._perfil.Data.Janelas = janelasSalvas
  if id == "_TODAS_" and rect == nil then
    table.clear(janelasSalvas)
  elseif rect == nil then
    janelasSalvas[id] = nil
  elseif type(rect) == "table"
    and type(rect.X) == "number" and rect.X == rect.X and math.abs(rect.X) < 10000
    and type(rect.Y) == "number" and rect.Y == rect.Y and math.abs(rect.Y) < 10000
    and type(rect.L) == "number" and rect.L == rect.L and rect.L >= 120 and rect.L <= 3840
    and type(rect.A) == "number" and rect.A == rect.A and rect.A >= 100 and rect.A <= 2160
  then
    janelasSalvas[id] = {
      X = math.round(rect.X),
      Y = math.round(rect.Y),
      L = math.round(rect.L),
      A = math.round(rect.A),
    }
  else
    return false, "Dimensoes de janela invalidas."
  end
  self._jogador:SetAttribute("LayoutJanelas", game:GetService("HttpService"):JSONEncode(janelasSalvas))
  return true
end

--- Método público LPOO (DadosJogador:DefinirConfiguracao).
function DadosJogador:DefinirConfiguracao(id, valor)
  if not self:EstaAtivo() then return false, "Dados ainda nao estao disponiveis." end
  local normalizado, opcao = Configuracoes.NormalizarOpcao(id, valor)
  if normalizado == nil or not opcao then return false, "Configuracao invalida." end
  if id == "TemaBeta" and not Beta.PodeUsar(self._jogador, normalizado) then
    return false, "Tema reservado a quem conquistou o emblema no teste beta."
  end
  local opcoesSalvas = type(self._perfil.Data.Configuracoes) == "table" and self._perfil.Data.Configuracoes or {}
  self._perfil.Data.Configuracoes = opcoesSalvas
  opcoesSalvas[id] = if normalizado ~= opcao.Padrao then normalizado else nil
  self._jogador:SetAttribute(id, normalizado)
  return true
end

--- Método público LPOO (DadosJogador:DefinirAtalho).
function DadosJogador:DefinirAtalho(original, tecla)
  if not self:EstaAtivo() then return false, "Dados ainda nao estao disponiveis." end
  if not Configuracoes.ValidarTecla(self._jogador, original, tecla) then
    return false, "Tecla reservada ou ja utilizada."
  end
  local padrao = original
  for _, acao in Configuracoes.Atalhos do
    if acao[1] == original then padrao = acao[3] or acao[1]; break end
  end
  local atalhosSalvos = type(self._perfil.Data.Atalhos) == "table" and self._perfil.Data.Atalhos or {}
  self._perfil.Data.Atalhos = atalhosSalvos
  atalhosSalvos[original] = if tecla ~= padrao then tecla else nil
  self._jogador:SetAttribute("Atalho_" .. original, tecla)
  return true
end

--- Método público LPOO (DadosJogador:RegistrarRecorde).
function DadosJogador:RegistrarRecorde(id, valor)
	if not self:EstaAtivo() then return false end
	local normalizado = Classificacao.Normalizar(valor)
	if not normalizado then return false end
	local recordes = self._perfil.Data.Recordes
	if not recordes then recordes = {}; self._perfil.Data.Recordes = recordes end
	local anterior = Classificacao.Normalizar(recordes[id]) or "0"
	if not Classificacao.Maior(normalizado, anterior) then return false end
	recordes[id] = normalizado
	if id == "Dinheiro" and #normalizado >= 309 then
		if not Beta.AtingiuE308(anterior) and Beta.AtingiuE308(normalizado) then
			self._jogador:SetAttribute("MarcoDinheiroE308", true)
		end
	end
	return true
end

--- Método público LPOO (DadosJogador:ObterRecordes).
function DadosJogador:ObterRecordes()
	return table.clone(self._perfil.Data.Recordes or {}),self._perfil.Data.GeracaoProgresso or 0
end

--- Método público LPOO (DadosJogador:ZerarProgresso).
function DadosJogador:ZerarProgresso()
	if not self:EstaAtivo() then return false,"Perfil indisponível." end
	local novo=reinicioTotal:Preparar({})
	novo.GeracaoProgresso=(self._perfil.Data.GeracaoProgresso or 0)+1
	novo.NomeJogador=self._jogador.Name
	self._perfil.Data=novo
	self._ganhos,self._ultimaTaxa="0","0"
	table.clear(self._amostrasGanhos)
	self:_PublicarAtributoProgresso("GanhosPorSegundo","0")
	return true,"Dados zerados. O jogador voltou ao início com o kit inicial."
end

--- Método público LPOO (DadosJogador:ObterUpgrade).
function DadosJogador:ObterUpgrade(id) return Upgrades.Nivel(self._perfil.Data,id) end
function DadosJogador:ObterCopiasRenascimento(maquinaId)
local recs = self._perfil.Data.RecompensasReencarnacao
local reg = type(recs) == "table" and recs[maquinaId]
if type(reg) == "table" and type(reg.Quantidade) == "number" then return reg.Quantidade end
return self:ObterQuantidade(maquinaId) or 0
end
--- Método público LPOO (DadosJogador:ObterVelocidadeMotores).
function DadosJogador:ObterVelocidadeMotores()
	local n=self._perfil.Data.VelocidadeMotores or 0
	return Upgrades.Valido(n) and math.min(n,self:ObterUpgrade("Motores")) or 0
end
--- Método público LPOO (DadosJogador:ComprarUpgrade).
function DadosJogador:ComprarUpgrade(id,nivelEsperado,ciclo)
	if not self:EstaAtivo() or ciclo~=(self._perfil.Data.Reencarnacoes or 0) then return false,"A progressão mudou. Abra a aba novamente." end
	local item=Upgrades.Item(id)
	if not item then return false,"Upgrade inválido." end
	local nivel=self:ObterUpgrade(id)
	if nivelEsperado~=nivel or nivel>=#item.Precos then return false,"O nível mudou ou já está no máximo." end
	local dados=self._perfil.Data
	local reqRen=Upgrades.RenascimentosNecessarios(item,nivel+1); if (dados.Reencarnacoes or 0)<reqRen then return false,"Disponível após "..reqRen.." renascimento(s)." end
	if not InteiroGrande.eValido(self:ObterSaldo()) then return false,"Saldo inválido." end
	local saldo=InteiroGrande.subtrair(self:ObterSaldo(),item.Precos[nivel+1])
	if not saldo then return false,"Dinheiro insuficiente." end
	if id=="Expansao" then
		dados.ExpansaoPlot=nivel+1
	else
		dados.Upgrades=dados.Upgrades or {}; dados.Upgrades[id]=nivel+1
		if id=="Motores" then dados.VelocidadeMotores=nivel+1 end
	end
	self:_DefinirSaldo(saldo)
	Historico.Evento(dados,"Upgrade",{Id=id,Nivel=nivel+1,Preco=item.Precos[nivel+1]})
	self:Sincronizar(); return true,"Upgrade adquirido."
end
--- Método público LPOO (DadosJogador:DefinirVelocidadeMotores).
function DadosJogador:DefinirVelocidadeMotores(nivel)
	if not self:EstaAtivo() or not Upgrades.Valido(nivel) or nivel>self:ObterUpgrade("Motores") then return false,"Velocidade não desbloqueada." end
	self._perfil.Data.VelocidadeMotores=nivel
	self:_PublicarAtributoProgresso("VelocidadeMotores",nivel)
	return true,"Velocidade alterada."
end

-- Consulta a regra com o saldo do perfil, sem confiar na quantidade de vidas sugerida pelo cliente.
function DadosJogador:ObterReencarnacao()
	if not self:EstaAtivo() then return nil, "Dados ainda nao estao disponiveis." end
	return regraReencarnacao:Calcular(self:ObterSaldo(), self._perfil.Data.Reencarnacoes or 0, self._perfil.Data.Vidas or 1)
end

-- O indice esperado impede repetir um pedido antigo depois do reinicio. Prepara tudo antes da unica
-- substituicao de Data; o servico remove em seguida os modelos e tokens do ciclo encerrado, sem yield.
function DadosJogador:Reencarnar(indiceEsperado)
	local estado, erro = self:ObterReencarnacao()
	if not estado then return false, erro end
	if indiceEsperado ~= estado.Reencarnacoes then return false, "A reencarnacao mudou. Confira a aba novamente." end
	if estado.VidasDisponiveis < 1 then return false, "Dinheiro insuficiente para reencarnar." end
	local dados = self._perfil.Data
	if (dados.Blueprints ~= nil and type(dados.Blueprints) ~= "table")
		or (dados.RecompensasReencarnacao ~= nil and type(dados.RecompensasReencarnacao) ~= "table")
	then return false, "Dados persistentes invalidos; nenhum progresso foi reiniciado." end
	local novo = reinicioReencarnacao:Preparar(dados)
	local preparou = pcall(function()
		PremiosRenascimento.Aplicar(novo, dados, estado.VidasDisponiveis)
		PremiosAscensao.Preservar(novo, dados)
	end)
	if not preparou then return false, "Recompensas invalidas; nenhum progresso foi reiniciado." end
	novo.Reencarnacoes, novo.Vidas = estado.Reencarnacoes + 1, estado.VidaDestino
novo.Upgrades = novo.Upgrades or {}
for _, upItem in Upgrades.Itens do
if upItem.Permanente and upItem.Id ~= "Expansao" then
novo.Upgrades[upItem.Id] = Upgrades.Nivel(dados, upItem.Id)
end
end
local capIni = Upgrades.CapitalInicial(novo.Upgrades.CapitalInicial or 0)
if capIni ~= "0" then novo.Dinheiro = capIni end
	Historico.Evento(novo,"Renascimento",{VidasAntes=dados.Vidas,VidasDepois=novo.Vidas,Dinheiro=dados.Dinheiro})
	self._perfil.Data = novo
	self._ganhos,self._ultimaTaxa="0","0"
	table.clear(self._amostrasGanhos)
	self:_PublicarAtributoProgresso("GanhosPorSegundo","0")
	self:RegistrarRecorde("Vidas", string.format("%.0f", novo.Vidas))
	return true, "Reencarnou: +" .. estado.VidasDisponiveis .. " vida(s).", estado
end

function DadosJogador:Ascender(indiceEsperado, geracaoEsperada)
	if not self:EstaAtivo() then return false, "Perfil indisponível." end
	local dados = self._perfil.Data
	local geracao = dados.GeracaoProgresso or 0
	local estado = RegraAscensao.Calcular(dados.Dinheiro, dados.Ascensoes or 0, dados.Transicoes or 0)
	if not estado or indiceEsperado ~= estado.Ascensoes or geracaoEsperada ~= geracao then
		return false, "O progresso mudou. Confira a aba Prestígio novamente."
	end
	if estado.Disponiveis == 0 then return false, "Saldo insuficiente para ascender." end
	local ok, novo = pcall(function()
		local novo = reinicioAscensao:Preparar(dados)
		novo.GeracaoProgresso = geracao + 1
		novo.Ascensoes, novo.Transicoes = estado.Ascensoes + 1, estado.Transicoes + estado.Disponiveis
		PremiosAscensao.Preservar(novo, dados)
		PremiosAscensao.Entregar(novo)
		Historico.Evento(novo, "Ascensão", {Ascensoes = novo.Ascensoes, Transicoes = novo.Transicoes, Ganhas = estado.Disponiveis})
		return novo
	end)
	if not ok then return false, "Dados de Ascensão inválidos. O progresso foi preservado." end
	self._perfil.Data = novo
	self._ganhos, self._ultimaTaxa, self._recebido = "0", "0", "0"
	table.clear(self._amostrasGanhos)
	self._proximaQuedaTutorial = nil
	self:_PublicarAtributoProgresso("GanhosPorSegundo", "0")
	self._jogador:SetAttribute("TutorialQueda", nil)
	return true, "Ascensão concluída · +" .. estado.Disponiveis .. (if estado.Disponiveis == 1 then " transição." else " transições."), estado
end

-- Grava a nova contagem no perfil e publica quantidade/configuracao para o cliente. E um metodo interno: a
-- operacao chamadora precisa ter validado o novo valor.
function DadosJogador:_DefinirQuantidade(maquinaId, quantidade)
	self._perfil.Data.Inventory[maquinaId] = quantidade
	self:_PublicarInventario(maquinaId)
end

-- Grava a string decimal no perfil e no atributo Dinheiro, fazendo o HUD acompanhar a mudanca. As validacoes
-- pertencem a operacao que calculou esse novo saldo.
function DadosJogador:_DefinirSaldo(saldo, recebido)
	local anterior=self:ObterSaldo()
	local ganho=recebido or (InteiroGrande.eValido(anterior) and InteiroGrande.subtrair(saldo,anterior))
	if ganho and ganho~="0" then self._recebido=InteiroGrande.somar(self._recebido,ganho); self._verificarAutoBlueprintDinheiro = true end
	self._perfil.Data.Dinheiro = saldo
	self:RegistrarRecorde("Dinheiro", saldo)
	self:_PublicarAtributoProgresso("Dinheiro", saldo)
end

--- Método público LPOO (DadosJogador:PublicarRecebimentos).
function DadosJogador:PublicarRecebimentos()
	if self._recebido~=self._recebidoPublicado then
		self._recebidoPublicado=self._recebido
		self:_PublicarAtributoProgresso("DinheiroRecebido",self._recebido)
	end
end

-- Recebe um valor decimal nao negativo e tenta soma-lo ao saldo de uma sessao ativa. Devolve true quando o
-- credito foi aplicado ou false se o perfil ou algum valor nao permite a operacao.
function DadosJogador:AdicionarDinheiro(valor)
	if not self:EstaAtivo() or not InteiroGrande.eValido(valor) then return false end
	local saldo = self:ObterSaldo()
	if not InteiroGrande.eValido(saldo) then
		warn("Dinheiro invalido no perfil de " .. self._jogador.Name)
		return false
	end
	self:_DefinirSaldo(InteiroGrande.somar(saldo, valor))
	self._ganhos = InteiroGrande.somar(self._ganhos, valor)
	return true
end

--- Método público LPOO (DadosJogador:PublicarGanhosPorSegundo).
function DadosJogador:PublicarGanhosPorSegundo(segundos)
	assert(type(segundos)=="number" and segundos>0 and segundos<math.huge,"Intervalo de ganhos inválido.")
	table.insert(self._amostrasGanhos,{Valor=self._ganhos,Segundos=segundos})
	local total,tempo="0",0
	-- A media dos ultimos 20 segundos evita alternar entre picos e zero entre vendas.
	for i=#self._amostrasGanhos,1,-1 do
		local amostra=self._amostrasGanhos[i]
		if tempo>=20 then table.remove(self._amostrasGanhos,i)
		else total=InteiroGrande.somar(total,amostra.Valor); tempo+=amostra.Segundos end
	end
	local taxa = InteiroGrande.multiplicarArredondado(total, string.format("%.6f", 1 / tempo))
	self:RegistrarRecorde("DinheiroPorSegundo", taxa)
	self._ganhos = "0"
	if taxa ~= self._ultimaTaxa then
		self._ultimaTaxa = taxa
		self:_PublicarAtributoProgresso("GanhosPorSegundo", taxa)
	end
end

-- O preco vem do catalogo do servidor; saldo e quantidade mudam juntos, sem esperar rede entre as alteracoes.
-- Recebe apenas o identificador; consulta o preco do catalogo e tenta retirar esse valor do saldo. Em sucesso
-- acrescenta uma unidade comum e devolve true e mensagem; uma recusa nao deve debitar dinheiro.
function DadosJogador:ComprarMaquina(maquinaId)
	if type(maquinaId) ~= "string" or #maquinaId > 64 then return false, "Maquina invalida." end
	local item = CatalogoMaquinas[maquinaId]
	if not item then return false, "Maquina nao encontrada na loja." end
	if item.Renascimento then return false, "Esta peca e obtida no renascimento." end
	if item.Receita then return false, "Esta peça é obtida por craft." end
	if item.Obtencao == "Ascensão" then return false, "Esta peça é obtida por Ascensão." end
	if not self:EstaAtivo() then return false, "Dados ainda nao estao disponiveis." end
	if not DisponibilidadeLoja(item, self._perfil.Data.Ascensoes, self._perfil.Data.Reencarnacoes) then
if (self._perfil.Data.Ascensoes or 0) == 0 and (item.RenascimentosMinimos or 0) > (self._perfil.Data.Reencarnacoes or 0) then
return false, "Peça disponível na loja após " .. item.RenascimentosMinimos .. " renascimento(s)."
end
return false, "Peça indisponível na loja neste estágio de Ascensão."
end
	if not InteiroGrande.eValido(self:ObterSaldo()) then return false, "Saldo invalido." end
	if type(self._perfil.Data.Inventory) ~= "table" then return false, "Inventario invalido." end
	local quantidade = self:ObterQuantidade(maquinaId)
	if not quantidade or quantidade >= 2 ^ 53 - 1 then
		return false, "Quantidade invalida no inventario."
	end
	if not pcall(self.ObterModificacoesInventario, self, maquinaId) then
		return false, "Inventario personalizado invalido."
	end
	-- A subtracao devolve nil se o saldo nao cobre o preco. So depois das conferencias o metodo grava saldo e
	-- quantidade, sem esperar rede entre essas escritas.
	local novoSaldo = InteiroGrande.subtrair(self:ObterSaldo(), item.Preco)
	if novoSaldo == nil then return false, "Dinheiro insuficiente." end
	self:_DefinirSaldo(novoSaldo)
	self:_DefinirQuantidade(maquinaId, quantidade + 1)
	return true, "Maquina comprada."
end

-- Vende a unidade mostrada na ficha e preserva as variantes restantes; uma ficha desatualizada e recusada.
-- Recebe o identificador e a configuracao que a ficha mostrava. Confere essa configuracao, prepara as
-- variantes restantes e devolve uma unidade por vez pelo preco integral do catalogo, retornando sucesso e
-- mensagem.
function DadosJogador:VenderMaquina(maquinaId, configuracaoEsperada)
	if type(maquinaId) ~= "string" or #maquinaId > 64 then return false, "Maquina invalida." end
	local item = CatalogoMaquinas[maquinaId]
	if not item then return false, "Maquina nao encontrada na loja." end
	if item.Renascimento then return false, "Recompensas de renascimento sao permanentes." end
	if item.Receita then return false, "Peças de craft são permanentes." end
	if item.Obtencao == "Ascensão" then return false, "Máquinas de Ascensão são permanentes." end
	if not self:EstaAtivo() then return false, "Dados ainda nao estao disponiveis." end
	local quantidade = self:ObterQuantidade(maquinaId)
	if not quantidade or quantidade == 0 then return false, "Voce nao possui esta peca no inventario." end
	if not InteiroGrande.eValido(self:ObterSaldo()) or not InteiroGrande.eValido(item.Preco) then
		return false, "Saldo ou preco invalido."
	end
	-- A ficha deve continuar mostrando a unidade que sera consumida, inclusive se for personalizada.
	if type(configuracaoEsperada) ~= "string"
		or configuracaoEsperada ~= self._jogador:GetAttribute("ConfiguracaoInventario_" .. maquinaId)
	then return false, "O inventario mudou. Confira a ficha antes de vender novamente." end
	-- Prepara em uma copia quais variantes restarao e verifica se a proxima configuracao pode ser codificada.
	-- Uma falha antes das escritas recusa a venda sem consumir estoque.
	local valido, variantes = pcall(function()
		self:ObterModificacoesInventario(maquinaId)
		local restantes = table.clone(self:_ObterVariantes(maquinaId))
		-- Quando a contagem total iguala a lista de variantes, nao ha unidade comum: a ficha mostra a primeira
		-- variante, que precisa ser removida. Havendo comuns, a lista permanece intacta.
		if quantidade == #restantes then table.remove(restantes, 1) end
		if quantidade - 1 == #restantes then PersonalizacaoMaquina.new(restantes[1]):Codificar() end
		return restantes
	end)
	if not valido then return false, "Inventario personalizado invalido." end
	-- Com a preparacao aceita, atualiza variantes, quantidade e saldo nesta sequencia de execucao. O valor
	-- devolvido e sempre o preco consultado no catalogo do servidor.
	local novoSaldo = InteiroGrande.somar(self:ObterSaldo(), item.Preco)
	self:_GravarVariantes(maquinaId, variantes)
	self:_DefinirQuantidade(maquinaId, quantidade - 1)
	self:_DefinirSaldo(novoSaldo)
	return true, "Peca vendida por $" .. AbreviarInteiro(item.Preco, false, self._jogador:GetAttribute("NotacaoNumerica"), self._jogador) .. "."
end

function DadosJogador:FabricarMaquina(maquinaId, ciclo, estoqueEsperado)
	local item = type(maquinaId) == "string" and #maquinaId <= 64 and CatalogoMaquinas[maquinaId]
	local receita = item and item.Receita
	if not receita then return false, "Receita inválida." end
	if not self:EstaAtivo() then return false, "Aguarde seus dados." end
	local dados = self._perfil.Data
	if ciclo ~= (dados.Reencarnacoes or 0) then return false, "O renascimento mudou. Confira a receita." end
	if type(estoqueEsperado) ~= "table" or #estoqueEsperado ~= #receita then return false, "Confira os ingredientes." end
	local premios = dados.RecompensasReencarnacao or {}
	if type(dados.Inventory) ~= "table" or type(premios) ~= "table"
		or (dados.InventarioPersonalizado ~= nil and type(dados.InventarioPersonalizado) ~= "table")
	then return false, "Inventário inválido." end

	-- Prepara todas as baixas e a próxima variante antes de modificar o perfil.
	local ok, mudancas, erro = pcall(function()
		local plano, naPlot = {}, {}
		for _, registro in dados.MaquinasColocadas or {} do
			local id = registro.MaquinaId
			naPlot[id] = (naPlot[id] or 0) + 1
		end
		local function adicionar(id, quantidade, variantes, premio)
			local proxima = if quantidade == #variantes then variantes[1] else nil
			plano[id] = {
				Quantidade = quantidade, Variantes = variantes, Premio = premio,
				Configuracao = PersonalizacaoMaquina.new(proxima):Codificar(),
			}
		end
		for i, id in receita do
			local quantidade = self:ObterQuantidade(id)
			if not quantidade or quantidade < 1 then return nil, "Falta: " .. CatalogoMaquinas[id].Nome .. "." end
			local esperado = estoqueEsperado[i]
			if type(esperado) ~= "table" or esperado.Quantidade ~= quantidade
				or type(esperado.Configuracao) ~= "string"
				or esperado.Configuracao ~= self._jogador:GetAttribute("ConfiguracaoInventario_" .. id)
			then return nil, "O inventário mudou. Confira a receita." end
			local variantes = table.clone(self:_ObterVariantes(id))
			if quantidade == #variantes then
				PersonalizacaoMaquina.new(variantes[1]):Codificar()
				table.remove(variantes, 1)
			end
			local premio
			if CatalogoMaquinas[id].Renascimento then
				local anterior = premios[id]
				local total = if anterior == nil then 0 else anterior.Quantidade
				assert(quantidadeValida(total), "Quantidade de recompensa inválida.")
				total = math.max(total, quantidade + (naPlot[id] or 0))
				assert(quantidadeValida(total), "Quantidade de recompensa inválida.")
				-- Uma entrada zerada mantém o tipo no sorteio de vidas extras.
				premio = {Quantidade = total - 1}
			end
			adicionar(id, quantidade - 1, variantes, premio)
		end
		local quantidade = self:ObterQuantidade(maquinaId)
		if not quantidade or quantidade >= 2^53 - 1 then return nil, "Inventário cheio para o resultado." end
		adicionar(maquinaId, quantidade + 1, self:_ObterVariantes(maquinaId))
		return plano
	end)
	if not ok then return false, "Dados dos ingredientes inválidos." end
	if not mudancas then return false, erro end

	dados.RecompensasReencarnacao = premios
	dados.InventarioPersonalizado = dados.InventarioPersonalizado or {}
	for id, mudanca in mudancas do
		dados.Inventory[id] = mudanca.Quantidade
		dados.InventarioPersonalizado[id] = if #mudanca.Variantes > 0 then mudanca.Variantes else nil
		if mudanca.Premio then premios[id] = mudanca.Premio end
	end
	for id, mudanca in mudancas do
		self:_PublicarAtributoProgresso("ConfiguracaoInventario_" .. id, mudanca.Configuracao)
		self:_PublicarAtributoProgresso("Inventario_" .. id, mudanca.Quantidade)
	end
	return true, item.Nome .. " fabricada e enviada ao inventário."
end

-- Recebe o registro ja validado de uma peca e consome uma variante compativel ou unidade comum. Se nao houver
-- uma utilizavel, tenta comprar; depois inclui o registro no terreno e reduz o estoque, devolvendo sucesso e
-- mensagem.
function DadosJogador:RegistrarColocacao(registro, emLote)
	if not self:EstaAtivo() then return false, "Dados ainda nao estao disponiveis." end
	local registros = self._perfil.Data.MaquinasColocadas
	local quantidade = self:ObterQuantidade(registro.MaquinaId)
	if type(registros) ~= "table" or not quantidade then
		return false, "Quantidade invalida no inventario."
	end
	local comprou = quantidade == 0
	local variantes = table.clone(self:_ObterVariantes(registro.MaquinaId))
	local indiceVariante
	-- Procura uma variante com as mesmas diferencas do registro desejado. Uma unidade personalizada
	-- incompativel deve continuar no inventario, em vez de ser consumida por uma peca comum.
	for i, modificacoes in variantes do
		if PersonalizacaoMaquina.Iguais(modificacoes, registro.Modificacoes or {}) then indiceVariante = i; break end
	end
	-- Sem variante compativel e sem unidades comuns, a colocacao precisa comprar outra unidade. A compra so e
	-- tentada depois que o servico aprovou o destino.
	comprou = not indiceVariante and quantidade == #variantes
	if comprou then
		local sucesso, mensagem = self:ComprarMaquina(registro.MaquinaId)
		if not sucesso then return false, mensagem end
		quantidade = self:ObterQuantidade(registro.MaquinaId)
	end
	-- Compra, consumo e registro nao podem ceder a execucao entre suas alteracoes.
	if indiceVariante then
		table.remove(variantes, indiceVariante)
		self:_GravarVariantes(registro.MaquinaId, variantes)
	end
	table.insert(registros, registro)
	self:_DefinirQuantidade(registro.MaquinaId, quantidade - 1)
	if not emLote then self:PublicarResumoPlot() end
	return true, comprou and "Maquina comprada e colocada." or "Maquina colocada."
end

-- Uma recusa de compra pula a unidade; uma excecao interna ainda restaura o perfil antes de responder.
function DadosJogador:RegistrarColocacoes(registros, troca)
	if not self:EstaAtivo() or type(registros) ~= "table" then
		return false, "Dados ainda nao estao disponiveis."
	end
	local quantidade = 0
	for indice, registro in registros do
		if type(indice) ~= "number" or indice % 1 ~= 0 or indice < 1 or indice > Limites.PecasPorGrupo
			or type(registro) ~= "table" or type(registro.MaquinaId) ~= "string"
		then return false, "Colocacoes invalidas." end
		quantidade += 1
	end
	if quantidade < 1 or quantidade > Limites.PecasPorGrupo or quantidade ~= #registros then
		return false, "Quantidade de colocacoes invalida."
	end

	local dados = self._perfil.Data
	if type(dados.Inventory) ~= "table" or type(dados.MaquinasColocadas) ~= "table"
		or (dados.InventarioPersonalizado ~= nil and type(dados.InventarioPersonalizado) ~= "table")
	then
		return false, "Inventario ou construcoes invalidos."
	end
	if troca then return self:_RegistrarTrocaBlueprint(registros, troca) end
	local anterior = {
		Dinheiro = dados.Dinheiro,
		Inventory = table.clone(dados.Inventory),
		MaquinasColocadas = table.clone(dados.MaquinasColocadas),
		InventarioPersonalizado = table.clone(dados.InventarioPersonalizado or {}),
	}
	local aceitos, ultimaRecusa = {}, "Nenhuma peca pode ser colocada."
	for _, registro in registros do
		local executou, sucesso, mensagem = pcall(self.RegistrarColocacao, self, registro, true)
		if not executou then
			dados.Dinheiro = anterior.Dinheiro
			dados.Inventory = anterior.Inventory
			dados.MaquinasColocadas = anterior.MaquinasColocadas
			dados.InventarioPersonalizado = anterior.InventarioPersonalizado
			self:Sincronizar()
			return false, "Nao foi possivel registrar as colocacoes."
		end
		if sucesso then table.insert(aceitos, registro) else ultimaRecusa = mensagem end
	end
	if #aceitos == 0 then return false, ultimaRecusa end
	self:PublicarResumoPlot()
	return true, string.format("%d de %d pecas colocadas.", #aceitos, quantidade), aceitos
end

-- O registro salvo sai do terreno e volta ao estoque com suas personalizacoes, sem criar uma unidade extra.
-- Localiza por identidade um registro que ja esta na lista do perfil. Guarda suas diferencas como variante,
-- remove a construcao e aumenta o estoque; uma recusa nao autoriza destruir o modelo no mundo.
function DadosJogador:RegistrarRecolhimento(registro)
	if not self:EstaAtivo() then return false, "Dados ainda nao estao disponiveis." end
	if type(registro) ~= "table" or not CatalogoMaquinas[registro.MaquinaId] then
		return false, "Registro de maquina invalido."
	end
	local registros = self._perfil.Data.MaquinasColocadas
	local indice = type(registros) == "table" and table.find(registros, registro)
	local quantidade = self:ObterQuantidade(registro.MaquinaId)
	if not indice or not quantidade or quantidade >= 2 ^ 53 - 1 then
		return false, "Nao foi possivel atualizar seu inventario."
	end
	local ok, variantes = pcall(function()
		local existentes = self:_ObterVariantes(registro.MaquinaId)
		local personalizacao = PersonalizacaoMaquina.new(registro.Modificacoes)
		local modificacoes = personalizacao:ObterDados()
		if not next(modificacoes) then return nil end
		personalizacao:Codificar()
		if quantidade == #existentes and existentes[1] then
			PersonalizacaoMaquina.new(existentes[1]):Codificar()
		end
		local copia = table.clone(existentes)
		table.insert(copia, modificacoes)
		return copia
	end)
	if not ok then return false, "Personalizacao ou inventario invalido." end
	if variantes then self:_GravarVariantes(registro.MaquinaId, variantes) end
	table.remove(registros, indice)
	self:_DefinirQuantidade(registro.MaquinaId, quantidade + 1)
	self:PublicarResumoPlot()
	return true, "Maquina devolvida ao inventario."
end

-- Prepara o retorno de varias unidades e valida identidade, estoque e personalizacoes antes de alterar o perfil.
-- A identidade dos registros liga os modelos do terreno as construcoes salvas.
function DadosJogador:RegistrarRecolhimentos(devolucoes, plotInteira)
	if not self:EstaAtivo() or type(devolucoes) ~= "table" or #devolucoes < 2 or (not plotInteira and #devolucoes > Limites.PecasPorGrupo) then
		return false, "Nao foi possivel atualizar seu inventario."
	end
	local registros = self._perfil.Data.MaquinasColocadas
	if type(registros) ~= "table" then return false, "Nao foi possivel atualizar seu inventario." end
	if plotInteira and #devolucoes~=#registros then return false,"A plot mudou. Tente novamente." end
	local porRegistro={}
	for i,r in registros do porRegistro[r]=i end

	local indices, vistos, porTipo = {}, {}, {}
	for _, devolucao in devolucoes do
		local registro = type(devolucao) == "table" and devolucao.Registro
		if type(registro) ~= "table" or vistos[registro] or not CatalogoMaquinas[registro.MaquinaId] then
			return false, "Nao foi possivel atualizar seu inventario."
		end
		local indice = porRegistro[registro]
		local quantidade = self:ObterQuantidade(registro.MaquinaId)
		if not indice or not quantidade then return false, "Nao foi possivel atualizar seu inventario." end
		vistos[registro] = true
		local tipo = porTipo[registro.MaquinaId]
		if not tipo then
			tipo = {
				Quantidade = quantidade, Variantes = table.clone(self:_ObterVariantes(registro.MaquinaId)),
				Devolvidas = 0,
			}
			porTipo[registro.MaquinaId] = tipo
		end
		tipo.Devolvidas += 1
		if tipo.Quantidade > 2 ^ 53 - 1 - tipo.Devolvidas then
			return false, "Nao foi possivel atualizar seu inventario."
		end
		if type(devolucao.Modificacoes) ~= "table" then return false, "Personalizacao invalida." end
		local sucesso, modificacoes = pcall(function()
			return PersonalizacaoMaquina.new(devolucao.Modificacoes):ObterDados()
		end)
		if not sucesso then return false, "Personalizacao invalida." end
		if next(modificacoes) then table.insert(tipo.Variantes, modificacoes) end
		table.insert(indices, indice)
	end

	-- Remover de indices decrescentes conserva a posicao de todos os registros restantes.
	table.sort(indices, function(a, b) return a > b end)
	for _, indice in indices do table.remove(registros, indice) end
	for maquinaId, tipo in porTipo do
		self:_GravarVariantes(maquinaId, tipo.Variantes)
		self._perfil.Data.Inventory[maquinaId] = tipo.Quantidade + tipo.Devolvidas
		self:_PublicarInventario(maquinaId)
	end
	self:PublicarResumoPlot()
	return true
end

-- Remove construcoes vendidas e credita o preco base do catalogo em uma unica transacao de perfil.
-- Cada registro precisa pertencer ao jogador; precos e saldo sao somados como texto para manter inteiros exatos.
function DadosJogador:VenderConstrucoes(construcoes)
	if not self:EstaAtivo() or type(construcoes) ~= "table" then
		return false, "Dados ainda nao estao disponiveis."
	end
	local dados = self._perfil.Data
	local registros = dados.MaquinasColocadas
	if type(registros) ~= "table" or not InteiroGrande.eValido(self:ObterSaldo()) then
		return false, "Saldo ou construcoes invalidos."
	end

	local quantidade = 0
	for indice in construcoes do
		if type(indice) ~= "number" or indice % 1 ~= 0 or indice < 1 or indice > Limites.PecasPorGrupo then
			return false, "Selecao de venda invalida."
		end
		quantidade += 1
	end
	if quantidade < 1 or quantidade > Limites.PecasPorGrupo then return false, "Quantidade de pecas invalida." end
	for indice = 1, quantidade do
		if construcoes[indice] == nil then return false, "Selecao de venda invalida." end
	end

	local indices, vistos, total = {}, {}, "0"
	for _, registro in construcoes do
		local maquinaId = type(registro) == "table" and registro.MaquinaId
		local item = type(maquinaId) == "string" and CatalogoMaquinas[maquinaId]
		if item and item.Renascimento then return false, "Recompensas de renascimento sao permanentes." end
		if item and item.Receita then return false, "Peças de craft são permanentes." end
		if item and item.Obtencao == "Ascensão" then return false, "Máquinas de Ascensão são permanentes." end
		local indice = table.find(registros, registro)
		if not indice or vistos[registro] or not item or not InteiroGrande.eValido(item.Preco) then
			return false, "Uma das pecas nao pode ser vendida."
		end
		vistos[registro] = true
		total = InteiroGrande.somar(total, item.Preco)
		table.insert(indices, indice)
	end

	local novoSaldo = InteiroGrande.somar(self:ObterSaldo(), total)
	table.sort(indices, function(a, b) return a > b end)
	for _, indice in indices do table.remove(registros, indice) end
	self:_DefinirSaldo(novoSaldo)
	self:PublicarResumoPlot()
	return true, "Pecas vendidas por $" .. AbreviarInteiro(total, false, self._jogador:GetAttribute("NotacaoNumerica"), self._jogador) .. "."
end

--- Retorna a instância do jogador associada a este controlador de dados.
--- @return Player
function DadosJogador:ObterJogador()
return self._jogador
end

--- Retorna a tabela de dados do perfil ativo do jogador de forma encapsulada.
--- @return table?
function DadosJogador:ObterDadosPerfil()
return self._perfil and self._perfil.Data or nil
end

--- Publica um atributo de progresso/inventário/plot no dono e em todos os visitantes Coop ativos nesta plot.
function DadosJogador:_PublicarAtributoProgresso(nome, valor)
if not self._emCoopVisitante then
self._jogador:SetAttribute(nome, valor)
end
if self._visitantesCoop then
for visitante in self._visitantesCoop do
if visitante and visitante.Parent and visitante:GetAttribute("CoopDonoUserId") == self._jogador.UserId then
visitante:SetAttribute(nome, valor)
end
end
end
end

--- Ativa ou desativa o modo visitante Coop neste perfil. Quando desativado, restaura todos os atributos próprios no HUD.
function DadosJogador:DefinirModoVisitanteCoop(ativo)
self._emCoopVisitante = ativo == true
if not self._emCoopVisitante and self:EstaAtivo() then
self._recebidoPublicado = nil
self:Sincronizar()
self:_PublicarAtributoProgresso("GanhosPorSegundo", self._ultimaTaxa or "0")
end
end

--- Registra um visitante Coop ativo para receber em tempo real os atributos de progresso desta plot.
function DadosJogador:AdicionarVisitanteCoop(visitante)
self._visitantesCoop = self._visitantesCoop or {}
self._visitantesCoop[visitante] = true
self:SincronizarVisitanteCoop(visitante)
end

--- Remove um visitante Coop da lista de replicação desta plot.
function DadosJogador:RemoverVisitanteCoop(visitante)
if self._visitantesCoop then
self._visitantesCoop[visitante] = nil
end
end

--- Copia imediatamente todos os atributos de progresso, estoque e plot deste dono para o visitante Coop.
function DadosJogador:SincronizarVisitanteCoop(visitante)
if not visitante or not visitante.Parent or not self:EstaAtivo() then return end
for _, item in Upgrades.Itens do
visitante:SetAttribute("Upgrade_" .. item.Id, self:ObterUpgrade(item.Id))
end
visitante:SetAttribute("VelocidadeMotores", self:ObterVelocidadeMotores())
visitante:SetAttribute("Dinheiro", self:ObterSaldo())
visitante:SetAttribute("DinheiroRecebido", self._recebido or "0")
visitante:SetAttribute("GanhosPorSegundo", self._ultimaTaxa or "0")
visitante:SetAttribute("Reencarnacoes", self._perfil.Data.Reencarnacoes or 0)
visitante:SetAttribute("Vidas", self._perfil.Data.Vidas or 1)
visitante:SetAttribute("Ascensoes", self._perfil.Data.Ascensoes or 0)
visitante:SetAttribute("Transicoes", self._perfil.Data.Transicoes or 0)
visitante:SetAttribute("GeracaoProgresso", self._perfil.Data.GeracaoProgresso or 0)
	visitante:SetAttribute("AutoBlueprintAtivo", self._perfil.Data.AutoBlueprintAtivo ~= false)
for maquinaId in CatalogoMaquinas do
local quantidade = self:ObterQuantidade(maquinaId)
local modificacoes = self:ObterModificacoesInventario(maquinaId)
visitante:SetAttribute("ConfiguracaoInventario_" .. maquinaId, PersonalizacaoMaquina.new(modificacoes):Codificar())
visitante:SetAttribute("Inventario_" .. maquinaId, quantidade)
end
local registros = self._perfil.Data.MaquinasColocadas
if type(registros) == "table" then
local contagens = {}
for _, registro in registros do
local id = type(registro) == "table" and registro.MaquinaId
if id and CatalogoMaquinas[id] then contagens[id] = (contagens[id] or 0) + 1 end
end
visitante:SetAttribute("PecasNaPlot", HttpService:JSONEncode(contagens))
else
visitante:SetAttribute("PecasNaPlot", nil)
end
end

function DadosJogador:ObterConfigCoop()
local d = self._perfil.Data
if type(d.Coop) ~= "table" then
d.Coop = { Limite = 4, Banidos = {} }
end
if type(d.Coop.Limite) ~= "number" then d.Coop.Limite = 4 end
if type(d.Coop.Banidos) ~= "table" then d.Coop.Banidos = {} end
return d.Coop
end

function DadosJogador:ObterLimiteCoop()
return math.clamp(math.round(self:ObterConfigCoop().Limite), 0, 8)
end

function DadosJogador:DefinirLimiteCoop(limite)
if not self:EstaAtivo() or type(limite) ~= "number" or limite ~= limite then return false end
local limpo = math.clamp(math.round(limite), 0, 8)
self:ObterConfigCoop().Limite = limpo
self._jogador:SetAttribute("LimiteCoop", limpo)
return true, limpo
end

function DadosJogador:EstaBanidoCoop(userId)
local banidos = self:ObterConfigCoop().Banidos
return banidos[tostring(userId)] ~= nil
end

function DadosJogador:BanirJogadorCoop(userId, nome)
if not self:EstaAtivo() or type(userId) ~= "number" then return false end
local banidos = self:ObterConfigCoop().Banidos
banidos[tostring(userId)] = if type(nome) == "string" and nome ~= "" then nome else tostring(userId)
return true
end

function DadosJogador:DesbanirJogadorCoop(userId)
if not self:EstaAtivo() then return false end
local banidos = self:ObterConfigCoop().Banidos
banidos[tostring(userId)] = nil
return true
end

function DadosJogador:DefinirAncoraBlueprint(id, minimo)
if not self:EstaAtivo() or type(id) ~= "string" then return false end
local blueprints = self._perfil.Data.Blueprints
if type(blueprints) ~= "table" then return false end
local x, y, z
if typeof(minimo) == "Vector3" then
x, y, z = minimo.X, minimo.Y, minimo.Z
elseif type(minimo) == "table" and #minimo == 3 then
x, y, z = minimo[1], minimo[2], minimo[3]
else
return false
end
if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then return false end
for _, bp in blueprints do
if type(bp) == "table" and bp.Id == id then
bp.AncoraMinimo = { x, y, z }
return true
end
end
return false
end

function DadosJogador:AutoBlueprintAtiva()
if not self:EstaAtivo() then return false end
return self._perfil.Data.AutoBlueprintAtivo ~= false
end

function DadosJogador:DefinirAutoBlueprintGlobal(ativo)
if not self:EstaAtivo() or type(ativo) ~= "boolean" then
return false, "Dados indisponíveis."
end
local dados = self._perfil.Data
dados.AutoBlueprintAtivo = ativo
self:_PublicarAtributoProgresso("AutoBlueprintAtivo", ativo)

if ativo then
local _, idsJaAtingidos, temFutura = self:ObterBlueprintAutoDinheiroPendente()
if idsJaAtingidos and #idsJaAtingidos > 0 then
self:MarcarBlueprintsAutoExecutados(idsJaAtingidos)
end
self._verificarAutoBlueprintDinheiro = temFutura == true
return true, "Automação de blueprints ativada."
else
self._verificarAutoBlueprintDinheiro = false
return true, "Automação de blueprints pausada."
end
end

function DadosJogador:CalcularCustoBlueprint(blueprint)
if type(blueprint) ~= "table" or type(blueprint.Pecas) ~= "table" then return "0" end
local total = "0"
for _, item in blueprint.Pecas do
local cat = type(item) == "table" and CatalogoMaquinas[item.MaquinaId]
if cat and not cat.Renascimento and not cat.Receita and cat.Obtencao ~= "Ascensão" and InteiroGrande.eValido(cat.Preco) then
total = InteiroGrande.somar(total, cat.Preco)
end
end
return total
end

--- Calcula para uma lista de peças de blueprint:
--- 1. Quantas peças da plot serão reaproveitadas;
--- 2. Quais registros da plot não serão usados e podem ser vendidos (e quanto valem);
--- 3. Quanto custa comprar na loja as peças que ainda faltam após usar estoque + plot.
function DadosJogador:AvaliarLiquidezBlueprint(pecasBlueprint, semPlot)
if not self:EstaAtivo() or type(pecasBlueprint) ~= "table" then return nil end
local saldoAtual = self:ObterSaldo()
if not InteiroGrande.eValido(saldoAtual) then return nil end
local necessarias = {}
local custoBruto = "0"
for _, item in pecasBlueprint do
local id = type(item) == "table" and item.MaquinaId
local cat = id and CatalogoMaquinas[id]
if cat then
necessarias[id] = (necessarias[id] or 0) + 1
if not cat.Renascimento and not cat.Receita and cat.Obtencao ~= "Ascensão" and InteiroGrande.eValido(cat.Preco) then
custoBruto = InteiroGrande.somar(custoBruto, cat.Preco)
end
end
end

local faltamDaPlot = {}
for id, qtd in necessarias do
local noEstoque = self:ObterQuantidade(id) or 0
faltamDaPlot[id] = math.max(0, qtd - noEstoque)
end

local naPlotUsadas = {}
local registrosParaRecolher = {}
local registrosVendaveisNaoUsados = {}
local valorVendaNaoUsadas = "0"

for _, reg in if semPlot then {} else self._perfil.Data.MaquinasColocadas or {} do
local id = type(reg) == "table" and reg.MaquinaId
local cat = id and CatalogoMaquinas[id]
if cat then
local precisa = faltamDaPlot[id] or 0
local usadas = naPlotUsadas[id] or 0
if usadas < precisa then
naPlotUsadas[id] = usadas + 1
registrosParaRecolher[reg] = true
else
local vendavel = not cat.Renascimento and not cat.Receita and cat.Obtencao ~= "Ascensão" and InteiroGrande.eValido(cat.Preco)
if vendavel then
table.insert(registrosVendaveisNaoUsados, reg)
valorVendaNaoUsadas = InteiroGrande.somar(valorVendaNaoUsadas, cat.Preco)
else
registrosParaRecolher[reg] = true
end
end
end
end

local custoFaltante, faltamPermanentes = "0", false
for id, qtd in necessarias do
local cat = CatalogoMaquinas[id]
local noEstoque = self:ObterQuantidade(id) or 0
local reaproveitadas = naPlotUsadas[id] or 0
local comprar = math.max(0, qtd - noEstoque - reaproveitadas)
if comprar > 0 then
if not DisponibilidadeLoja(cat, self._perfil.Data.Ascensoes, self._perfil.Data.Reencarnacoes) or not InteiroGrande.eValido(cat.Preco) then
faltamPermanentes = true
else
local subtotal = InteiroGrande.multiplicar(cat.Preco, tostring(comprar))
custoFaltante = InteiroGrande.somar(custoFaltante, subtotal)
end
end
end

local patrimonioDisponivel = InteiroGrande.somar(saldoAtual, valorVendaNaoUsadas)

return {
CustoBruto = custoBruto,
CustoFaltante = custoFaltante,
ValorVendaNaoUsadas = valorVendaNaoUsadas,
PatrimonioDisponivel = patrimonioDisponivel,
PodePagarTudo = not faltamPermanentes and not InteiroGrande.menor(patrimonioDisponivel, custoFaltante),
PrecisaVenderPlot = InteiroGrande.menor(saldoAtual, custoFaltante),
RegistrosParaRecolher = registrosParaRecolher,
RegistrosVendaveisNaoUsados = registrosVendaveisNaoUsados,
}
end

--- Executa de forma transacional na plot inteira:
--- recolhe as peças reaproveitadas/permanentes para o estoque e vende as peças não usadas para somar ao saldo.
local function liquidarPlotParaBlueprint(self, devolucoes, registrosParaVender)
if not self:EstaAtivo() then return false, "Dados indisponíveis." end
local dados = self._perfil.Data
local colocadas = dados.MaquinasColocadas
if type(colocadas) ~= "table" or not InteiroGrande.eValido(self:ObterSaldo()) then
return false, "Construções ou saldo inválidos."
end

local porRegistro = {}
for i, r in colocadas do porRegistro[r] = i end

local indicesRemover, vistos, porTipo = {}, {}, {}

for _, dev in devolucoes or {} do
local reg = type(dev) == "table" and dev.Registro
local idx = reg and porRegistro[reg]
local qtd = reg and self:ObterQuantidade(reg.MaquinaId)
if not idx or vistos[reg] or not qtd then
return false, "Não foi possível recolher uma das peças da plot."
end
vistos[reg] = true
local tipo = porTipo[reg.MaquinaId]
if not tipo then
tipo = {
Quantidade = qtd,
Variantes = table.clone(self:_ObterVariantes(reg.MaquinaId)),
Devolvidas = 0,
}
porTipo[reg.MaquinaId] = tipo
end
tipo.Devolvidas += 1
if not quantidadeValida(tipo.Quantidade + tipo.Devolvidas) then
return false, "Estoque cheio para recolher uma das peças da plot."
end
local okMod, mods = pcall(function()
return PersonalizacaoMaquina.new(dev.Modificacoes or reg.Modificacoes):ObterDados()
end)
if not okMod then return false, "Personalização inválida ao recolher peça." end
if next(mods) then table.insert(tipo.Variantes, mods) end
table.insert(indicesRemover, idx)
end

local totalVenda = "0"
for _, reg in registrosParaVender or {} do
local idx = type(reg) == "table" and porRegistro[reg]
local item = reg and CatalogoMaquinas[reg.MaquinaId]
if not idx or vistos[reg] or not item or item.Renascimento or item.Receita or item.Obtencao == "Ascensão" or not InteiroGrande.eValido(item.Preco) then
return false, "Uma das peças da plot não pode ser vendida."
end
vistos[reg] = true
totalVenda = InteiroGrande.somar(totalVenda, item.Preco)
table.insert(indicesRemover, idx)
end

table.sort(indicesRemover, function(a, b) return a > b end)
for _, idx in indicesRemover do
table.remove(colocadas, idx)
end

for maquinaId, tipo in porTipo do
self:_GravarVariantes(maquinaId, tipo.Variantes)
dados.Inventory[maquinaId] = tipo.Quantidade + tipo.Devolvidas
self:_PublicarInventario(maquinaId)
end

if totalVenda ~= "0" then
self:_DefinirSaldo(InteiroGrande.somar(self:ObterSaldo(), totalVenda))
end

return true, totalVenda
end

function DadosJogador:_RegistrarTrocaBlueprint(registros, troca)
	local dados = self._perfil.Data
	local preparado = {
		Inventory = table.clone(dados.Inventory),
		InventarioPersonalizado = table.clone(dados.InventarioPersonalizado or {}),
		MaquinasColocadas = table.clone(dados.MaquinasColocadas),
		Dinheiro = dados.Dinheiro,
		Ascensoes = dados.Ascensoes,
	}
	-- Preparar em cópias mantém os registros antigos ligados aos modelos até todas as peças serem aceitas.
	local ensaio = DadosJogador.new(self._jogador, {Data=preparado, IsActive=function() return self:EstaAtivo() end})
	local alterados, configuracoes = {}, {}
	function ensaio:_PublicarInventario(maquinaId) alterados[maquinaId] = true end
	function ensaio:_DefinirSaldo(saldo) preparado.Dinheiro = saldo end
	local executou, ok, valorVenda = pcall(function()
		local liquidou, saldoVendas = liquidarPlotParaBlueprint(ensaio, troca.Devolucoes, troca.Vendas)
		if not liquidou then return false, saldoVendas end
		for _, registro in registros do
			local colocou, mensagem = ensaio:RegistrarColocacao(registro, true)
			if not colocou then return false, mensagem end
		end
		for maquinaId in alterados do
			configuracoes[maquinaId] = PersonalizacaoMaquina.new(ensaio:ObterModificacoesInventario(maquinaId)):Codificar()
		end
		return true, saldoVendas
	end)
	if not executou then return false, "Não foi possível preparar a substituição da plot." end
	if not ok then return false, valorVenda end

	dados.Inventory = preparado.Inventory
	dados.InventarioPersonalizado = preparado.InventarioPersonalizado
	dados.MaquinasColocadas = preparado.MaquinasColocadas
	self:RegistrarRecorde("Dinheiro", InteiroGrande.somar(self:ObterSaldo(), valorVenda))
	self:_DefinirSaldo(preparado.Dinheiro, valorVenda)
	for maquinaId, configuracao in configuracoes do self:_PublicarInventario(maquinaId, configuracao) end
	self:PublicarResumoPlot()
	return true, string.format("%d de %d pecas colocadas.", #registros, #registros), registros
end

function DadosJogador:ConfigurarAutoBlueprint(id, opcoes)
if not self:EstaAtivo() or type(id) ~= "string" or type(opcoes) ~= "table" then
return false, "Dados ou parâmetros inválidos."
end
local dados = self._perfil.Data
local blueprints = dados.Blueprints
if type(blueprints) ~= "table" then return false, "Blueprints indisponíveis." end
dados.BlueprintsExecutadosCiclo = type(dados.BlueprintsExecutadosCiclo) == "table" and dados.BlueprintsExecutadosCiclo or {}

local alvo
for _, bp in blueprints do
if type(bp) == "table" and bp.Id == id then
alvo = bp
break
end
end
if not alvo then return false, "Esse blueprint não existe." end

local msgExtra = nil
if opcoes.AutoRenascimento ~= nil then
if opcoes.AutoRenascimento == true then
for _, bp in blueprints do
if type(bp) == "table" then
bp.AutoRenascimento = if bp.Id == id then true else nil
end
end
msgExtra = "Definido para iniciar automaticamente ao Renascer."
else
alvo.AutoRenascimento = nil
msgExtra = "Início automático no Renascimento desativado."
end
end

if opcoes.LimparAutoDinheiro == true then
alvo.AutoDinheiro = nil
alvo.ModoAutoDinheiro = nil
dados.BlueprintsExecutadosCiclo[id] = nil
msgExtra = "Meta de dinheiro automático desativada."
elseif opcoes.UsarCusto == true then
local custo = self:CalcularCustoBlueprint(alvo)
if not InteiroGrande.eValido(custo) or custo == "0" then
return false, "Esta blueprint não possui custo em dinheiro na loja. Digite um valor manual."
end
alvo.AutoDinheiro = custo
alvo.ModoAutoDinheiro = "Custo"
local avaliacao = self:AvaliarLiquidezBlueprint(alvo.Pecas)
if avaliacao and avaliacao.PodePagarTudo then
dados.BlueprintsExecutadosCiclo[id] = true
msgExtra = "Meta pelo custo salva! Como seu dinheiro + plot atual já cobrem o valor, ela disparará no próximo ciclo."
else
dados.BlueprintsExecutadosCiclo[id] = nil
self._verificarAutoBlueprintDinheiro = true
msgExtra = "Meta definida pelo custo da blueprint (considerando dinheiro + venda das peças não usadas da plot)!"
end
elseif opcoes.AutoDinheiro ~= nil then
if not InteiroGrande.eValido(opcoes.AutoDinheiro) or opcoes.AutoDinheiro == "0" then
return false, "Valor de dinheiro inválido."
end
alvo.AutoDinheiro = opcoes.AutoDinheiro
alvo.ModoAutoDinheiro = "Valor"
local avaliacao = self:AvaliarLiquidezBlueprint(alvo.Pecas)
local patrimonio = avaliacao and avaliacao.PatrimonioDisponivel or self:ObterSaldo()
if avaliacao and avaliacao.PodePagarTudo and not InteiroGrande.menor(patrimonio, opcoes.AutoDinheiro) then
dados.BlueprintsExecutadosCiclo[id] = true
msgExtra = "Meta salva! Como seu patrimônio atual já atingiu esse valor, ela disparará no próximo ciclo."
else
dados.BlueprintsExecutadosCiclo[id] = nil
self._verificarAutoBlueprintDinheiro = true
msgExtra = "Meta salva! A blueprint iniciará assim que seu dinheiro + peças não usadas da plot atingirem esse valor."
end
end

return true, msgExtra or "Automação do blueprint atualizada.", alvo
end

function DadosJogador:ObterBlueprintAutoDinheiroPendente()
if not self:EstaAtivo() or not self:AutoBlueprintAtiva() then return nil, nil, false end
local dados = self._perfil.Data
local blueprints = dados.Blueprints
if type(blueprints) ~= "table" or #blueprints == 0 then return nil, nil, false end
local saldo = self:ObterSaldo()
if not InteiroGrande.eValido(saldo) then return nil, nil, false end

local executados = dados.BlueprintsExecutadosCiclo
if type(executados) ~= "table" then
executados = {}
dados.BlueprintsExecutadosCiclo = executados
end

local escolhida = nil
local metaEscolhida = nil
local idsAtingidos = {}
local temAlgumaFutura = false

for _, bp in blueprints do
if type(bp) == "table" and not executados[bp.Id] then
local modo = bp.ModoAutoDinheiro
local meta = if modo == "Custo" then self:CalcularCustoBlueprint(bp) else bp.AutoDinheiro
if type(meta) == "string" and InteiroGrande.eValido(meta) and meta ~= "0" then
local avaliacao = self:AvaliarLiquidezBlueprint(bp.Pecas)
local atingiu = avaliacao and avaliacao.PodePagarTudo
	and (modo == "Custo" or not InteiroGrande.menor(avaliacao.PatrimonioDisponivel, meta))
if atingiu then
table.insert(idsAtingidos, bp.Id)
if not escolhida or InteiroGrande.menor(metaEscolhida, meta) then
escolhida = bp
metaEscolhida = meta
end
else
temAlgumaFutura = true
end
end
end
end

return escolhida, idsAtingidos, temAlgumaFutura
end

function DadosJogador:MarcarBlueprintsAutoExecutados(ids)
if not self:EstaAtivo() or type(ids) ~= "table" then return end
local dados = self._perfil.Data
dados.BlueprintsExecutadosCiclo = type(dados.BlueprintsExecutadosCiclo) == "table" and dados.BlueprintsExecutadosCiclo or {}
for _, id in ids do
if type(id) == "string" then
dados.BlueprintsExecutadosCiclo[id] = true
end
end
end

return DadosJogador
