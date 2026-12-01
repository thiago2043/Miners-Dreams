local fs = require("@lune/fs")
local serde = require("@lune/serde")
local r = require("./suporte/modelos")
local carregar = require("./suporte/carregador")({
	Instance = r.Instance, Vector3 = r.Vector3, CFrame = r.CFrame,
	Color3 = r.Color3, ColorSequence = r.ColorSequence, Enum = r.Enum, typeof = r.typeof,
}, {LocalizationService = {}, TweenService = {}, RunService = {IsClient = function() return false end}})
local catalogo = carregar("src/shared/CatalogoMaquinas")
local disponivel = carregar("src/shared/DisponibilidadeLoja")
local dadosJogador = carregar("src/server/Data/DadosJogador")
local template = carregar("src/server/Data/Template")
local inteiro = carregar("src/shared/InteiroGrande")
local interpretarPreco = carregar("src/shared/InterpretarInteiro")
local maquina = carregar("src/server/Maquinas/Maquina")
local minerio = carregar("src/server/Minerio")
local projeto = serde.decode("json", fs.readFile("default.project.json")).tree.ReplicatedStorage.ModelosMaquinas
local bloco = carregar("src/shared/Medidas").Bloco

local terreno = r.Instance.new("Model")
terreno:SetAttribute("DonoUserId", 1)
terreno:SetAttribute("TerrenoId", 1)
for _, nome in {"Maquinas", "Minerios"} do
	local pasta = r.Instance.new("Folder")
	pasta.Name, pasta.Parent = nome, terreno
end

local codigos = {}
for _, item in catalogo do
	for _, componente in item.Componentes do
		local codigo = componente.TipoModificador
		assert(not codigo or not codigos[codigo], tostring(codigo))
		if codigo then codigos[codigo] = true end
	end
end

for _, caso in {{"loja-intermediaria", 80}, {"loja-pos-ascensao", 100}} do
	local modelos = serde.decode("json", fs.readFile("modelos/" .. caso[1] .. "/modelos.json"))
	assert(#modelos == caso[2])
	for _, entrada in modelos do
		local id = entrada.id
		local item = assert(catalogo[id], id)
		assert(template.Inventory[id] == 0 and projeto[id]["$path"] == entrada.arquivo, id)
		assert(item.Nome == entrada.nome and item.CodigoVisual == entrada.codigo, id)
		if caso[1] == "loja-intermediaria" then
			assert(item.Preco == entrada.preco and disponivel(item, 0) and not disponivel(item, 1), id)
		else
			local estreia = math.max(1, 5 * (entrada.serie - 1))
			assert(item.AscensoesMinimas == estreia, id)
			assert(not disponivel(item, estreia - 1) and disponivel(item, estreia), id)
			assert(#item.Preco > 309 and #item.Preco <= 308 + 100 * estreia, id)
		end

		local modelo = r.deserializeModel(fs.readFile(entrada.arquivo))[1]
		assert(modelo.HitboxConstrucao.Size == r.Vector3.new(table.unpack(item.Blocos)) * bloco, id)
		modelo.Parent = terreno.Maquinas
		modelo:SetAttribute("DonoUserId", 1)
		modelo:SetAttribute("TerrenoId", 1)
		local cfg = item.Componentes[#item.Componentes]
		local emitidos, sensores, transportadores, pagamento = 0, {}, 0, nil
		local sim = {
			RegistrarSensor = function(_, _, sensor) table.insert(sensores, sensor) end,
			RegistrarTransportador = function() transportadores += 1 end,
			RegistrarMinerio = function(_, ore)
				assert(ore:ObterValor() == cfg.Minerio.Valor, id)
				emitidos += 1
				ore:Consumir()
			end,
			RemoverComponente = function() end,
		}
		local instancia = maquina.new(modelo, terreno, item, sim)
		function instancia:ObterDadosDono()
			return {RegistrarRecorde = function() end, AdicionarDinheiro = function(_, valor) pagamento = valor; return true end}
		end
		if cfg.Tipo == "Soltador" then
			local saida = modelo.PrimaryPart.SaidaMinerio
			saida.WorldCFrame = saida.Parent.CFrame * saida.CFrame
			instancia:Atualizar(0)
			instancia:Atualizar(cfg.Intervalo * .99)
			assert(emitidos == 1, id)
			instancia:Atualizar(cfg.Intervalo)
			assert(emitidos == 2, id)
		else
			instancia:Atualizar(0)
			assert(transportadores == 1 and #sensores == (entrada.etapas or 1), id)
			local ore = minerio.Criar({Valor = "10", Tamanho = {.75, .75, .75}}, r.CFrame.identity, terreno)
			local efeito = instancia._componentes[2]
			if cfg.Tipo == "Vendedor" then
				efeito:Receber(ore, sensores[1])
				assert(pagamento == inteiro.multiplicarArredondado("10", cfg.Multiplicador) and not ore:ObterParte().Parent, id)
			else
				local esperado = "10"
				for etapa, sensor in sensores do
					efeito:Receber(ore, sensor)
					esperado = inteiro.multiplicarArredondado(esperado, cfg.MultiplicadoresFaixas[etapa])
					assert(ore:ObterValor() == esperado, id)
				end
				assert(ore:ObterUsosModificador("UsosModificador_" .. cfg.TipoModificador) == 1, id)
				ore:Consumir()
			end
		end
		instancia:Destruir()
		modelo:Destroy()
	end
end

assert(catalogo.LojaPosAscM01.Preco == interpretarPreco("1.65e384"))
local jogador = {SetAttribute = function() end, GetAttribute = function() end, UserId = 1, Name = "Teste"}
local troca = {Devolucoes = {}, Vendas = {}}
for _, caso in {
	{"LojaIntermediariaX01", 1, 0}, {"LojaPosAscM01", 0, 1},
	{"LojaPosAscX07", 4, 5}, {"LojaPosAscX60", 44, 45},
} do
	local id, fechado, aberto = table.unpack(caso)
	local preco = catalogo[id].Preco
	local perfil = {Data = {
		Ascensoes = fechado, Dinheiro = preco, Inventory = {[id] = 0}, MaquinasColocadas = {},
	}, IsActive = function() return true end}
	local dados = dadosJogador.new(jogador, perfil)
	local pecas = {{MaquinaId = id}}
	assert(not dados:ComprarMaquina(id), id)
	assert(not dados:RegistrarColocacoes(pecas), id)
	assert(not dados:AvaliarLiquidezBlueprint(pecas).PodePagarTudo, id)
	assert(not dados:RegistrarColocacoes(pecas, troca), id)
	assert(dados:ObterSaldo() == preco and dados:ObterQuantidade(id) == 0, id)
	perfil.Data.Ascensoes = aberto
	assert(dados:AvaliarLiquidezBlueprint(pecas).PodePagarTudo, id)
	assert(dados:ComprarMaquina(id) and dados:ObterSaldo() == "0" and dados:ObterQuantidade(id) == 1, id)
	perfil.Data.Inventory[id], perfil.Data.Dinheiro = 0, preco
	assert(dados:RegistrarColocacoes(pecas, troca) and dados:ObterSaldo() == "0" and #dados:ObterConstrucoes() == 1, id)
end

local grade = carregar("src/client/GradePecas")
local function testarGrade(modo, ascensoes, peca, esperado)
	local botao = {}
	local function obterBotao() return botao end
	local objeto = setmetatable({
		_ids = {peca}, _itens = {[peca] = {Botao = {ObterInstancia = obterBotao}, SeloPrioridade = {}, Colocadas = 0}},
		_busca = {Text = ""}, _ordenar = {ObterInstancia = function() return {} end}, _vazio = {},
		_loja = modo ~= "Novas", _administrativo = modo == "CatalogoADM", _modo = modo,
		_AtualizarPainelFiltrosUI = function() end, _DimensionarGrade = function() end, _AtualizarDica = function() end,
		_PertenceCategoria = function() return true end, _AtendeFiltrosAvancados = function() return true end,
		_ItemBateAlvoPrioridadeExato = function() return false end, _ContarFiltrosEPrioridadesAtivos = function() return 0 end,
	}, grade)
	objeto:DefinirSaldo(catalogo[peca].Preco, ascensoes)
	objeto:ConcluirAtualizacao()
	assert(botao.Visible == esperado, modo .. "/" .. peca)
end
testarGrade("Loja", 0, "LojaIntermediariaX01", true)
testarGrade("Loja", 1, "LojaIntermediariaX01", false)
testarGrade("Loja", 0, "LojaPosAscM01", false)
testarGrade("Loja", 1, "LojaPosAscM01", true)
testarGrade("Novas", 0, "LojaPosAscM01", false)
testarGrade("Novas", 1, "LojaPosAscM01", true)
testarGrade("CatalogoADM", 0, "LojaPosAscM01", true)

print("LOJAS_POR_ASCENSAO_OK: 180 modelos, geração, venda, faixas, desbloqueios e exibição na loja.")
