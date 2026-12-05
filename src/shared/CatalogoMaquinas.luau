-- Definicoes compartilhadas: nome, preco, volume e parametros dos comportamentos. Variantes existentes
-- reutilizam as mesmas classes.
local escala = require(script.Parent.Medidas).Bloco / 4
local function mineradora(nome, preco, blocos, intervalo, valor, atalho)
	return {
		Nome = "Mineradora " .. nome, Preco = preco, Blocos = blocos, Atalho = atalho,
		Componentes = { {
			Tipo = "Soltador", Saida = "SaidaMinerio", Intervalo = intervalo,
			Minerio = { Valor = valor, Tamanho = { escala, escala, escala } },
		} },
	}
end

local function modificador(codigo, nome, preco, blocos, etapas, multiplicador, limite, temEsteira)
	local componentes = {}
	if temEsteira then table.insert(componentes, { Tipo = "Transportador", Parte = "Correia", Velocidade = 6 }) end
	table.insert(componentes, {
		Tipo = "Modificador", Sensor = "SensorEntrada", TipoModificador = codigo, Etapas = etapas,
		Multiplicador = multiplicador, LimiteUsos = limite,
	})
	return { Nome = nome, Preco = preco, Blocos = blocos, Componentes = componentes }
end

local function fornalha(nome, preco, blocos, multiplicador, atalho)
	return {
		Nome = "Fornalha " .. nome, Preco = preco, Blocos = blocos, Atalho = atalho,
		Componentes = {
			{ Tipo = "Transportador", Parte = "BandejaEntrada", Velocidade = 6, ExibirSeta = false },
			{ Tipo = "Vendedor", Sensor = "SensorEntrada", Multiplicador = multiplicador, Bonus = "0" },
		},
	}
end

local catalogo = {
	-- A chave deve corresponder ao nome do Model em ModelosMaquinas. Nome e texto da interface; Atalho usa o
	-- nome da tecla no Enum.KeyCode; Preco e um inteiro decimal em texto.
	-- Valores da proposta revisada; precos e valores de minerio permanecem inteiros decimais exatos.
	MineradoraBasica        = mineradora("básica",        "100",                      { 2, 2, 2 },   2,    "5"),
	MineradoraCobre         = mineradora("de cobre",      "1500",                     { 2, 3, 2 },   1.5,  "15"),
	MineradoraFerro         = mineradora("de ferro",      "100000",                   { 3, 3, 2 },   1.2,  "45"),
	MineradoraIndustrial    = mineradora("industrial",    "10000000",                 { 3, 3, 3 },   1,    "150"),
	MineradoraPressurizada  = mineradora("pressurizada",  "750000000",                { 3, 3, 3 },   1.5,  "1200"),
	MineradoraCristalina    = mineradora("cristalina",    "50000000000",              { 4, 4, 4 },   1.2,  "6000"),
	MineradoraRessonante    = mineradora("ressonante",    "2000000000000",            { 4, 5, 3 },   1.5,  "18000"),
	MineradoraPlasma        = mineradora("de plasma",     "100000000000000",          { 5, 5, 4 },   1,    "75000"),
	MineradoraAtomica       = mineradora("atômica",       "5000000000000000",         { 5, 5, 4 },   1.25, "350000"),
	MineradoraQuantica      = mineradora("quântica",      "250000000000000000",       { 6, 5, 6 },   1.5,  "2000000"),
	MineradoraSingularidade = mineradora("singularidade", "25000000000000000000",     { 7, 6, 7 },   1.2,  "15000000"),
	MineradoraEstelar       = mineradora("estelar",       "2500000000000000000000",   { 9, 8, 9 },   1,    "90000000"),
	MineradoraGalactica     = mineradora("galáctica",     "500000000000000000000000", { 10, 8, 10 }, 1.25, "500000000"),
	Esteira2x2 = {
		Nome = "Esteira 2×2", Preco = "25", Blocos = { 2, 1, 2 },
		Componentes = { { Tipo = "Transportador", Parte = "Correia", Velocidade = 6 } },
	},
	Esteira1x1 = {
		Nome = "Esteira 1×1", Preco = "1000000", Blocos = { 1, 1, 1 },
		Componentes = { { Tipo = "Transportador", Parte = "Correia", Velocidade = 6 } },
	},
	Centralizadora2x2 = {
		Nome = "Centralizadora 2×2", Preco = "25", Blocos = { 2, 1, 2 },
		Componentes = {
			{ Tipo = "Transportador", Parte = "CorreiaEsquerda", Velocidade = 6 },
			{ Tipo = "Transportador", Parte = "CorreiaDireita", Velocidade = 6 },
		},
	},
	Centralizadora1x1 = {
		Nome = "Centralizadora 1×1", Preco = "1000000", Blocos = { 1, 1, 1 },
		Componentes = {
			{ Tipo = "Transportador", Parte = "CorreiaEsquerda", Velocidade = 6 },
			{ Tipo = "Transportador", Parte = "CorreiaDireita", Velocidade = 6 },
		},
	},
	Parede1x1 = {
		Nome = "Parede 1×1×1", Preco = "25", Blocos = { 1, 1, 1 }, Componentes = {},
	},
	FornalhaBasica      = fornalha("básica",     "100",                  { 2, 1, 2 }, "1"),
	FornalhaReforcada   = fornalha("reforçada",  "3000",                 { 2, 2, 2 }, "1.5"),
	FornalhaIndustrial  = fornalha("industrial", "1000000",              { 3, 2, 3 }, "3"),
	FornalhaTermica     = fornalha("térmica",    "500000000",            { 4, 3, 3 }, "5"),
	FornalhaPlasma      = fornalha("de plasma",  "250000000000",         { 3, 3, 4 }, "8"),
	FornalhaMolecular   = fornalha("molecular",  "25000000000000",       { 4, 4, 4 }, "12"),
	FornalhaQuantica    = fornalha("quântica",   "1000000000000000",     { 5, 4, 4 }, "20"),
	FornalhaEstelar     = fornalha("estelar",    "100000000000000000",   { 4, 5, 5 }, "35"),
	FornalhaGalactica   = fornalha("galáctica",  "10000000000000000000", { 5, 5, 5 }, "60"),
	-- Tipos da proposta revisada: usos contam a peca inteira, nao cada etapa.
	JatoMineral               = modificador("A0", "Jato mineral", "100000000000000000000", { 1, 1, 1 }, 1, "3.8", 1, false),
	BanhoCobre                = modificador("H1", "Banho de cobre", "3000000000000000000000000", { 3, 1, 2 }, 1, "4.5", 1, true),
	PrensaTripla              = modificador("N01", "Prensa tripla", "750", { 4, 2, 4 }, 3, "1.2", 3, true),
	PrensaMinerio             = modificador("V1", "Prensa de minério", "10000", { 3, 2, 2 }, 1, "1.4", 4, true),
	LaserBasico               = modificador("N02", "Laser básico", "300000000000000000000", { 1, 1, 1 }, 1, "5.5", 1, false),
	RefinadorCobre            = modificador("H2", "Refinador de cobre", "75000", { 4, 2, 3 }, 2, "1.37", 4, true),
	BobinaDupla               = modificador("N03", "Bobina dupla", "40000000000000000000000000", { 3, 1, 3 }, 1, "8", 1, true),
	Ionizador                 = modificador("N04", "Ionizador", "1000000000000000000000000", { 2, 3, 2 }, 1, "1.6", 4, false),
	RefinadorIndustrial       = modificador("V2", "Refinador industrial", "1500000", { 4, 3, 4 }, 2, "1.45", 4, true),
	LaserIndustrial           = modificador("N05", "Laser industrial", "20000000", { 4, 1, 2 }, 2, "2", 1, true),
	RaioPlasma                = modificador("N06", "Raio de plasma", "75000000", { 4, 3, 3 }, 1, "3.1", 1, true),
	BobinaInducao             = modificador("N07", "Bobina de indução", "250000000", { 4, 3, 3 }, 2, "1.8", 2, true),
	CamaraMagnetica           = modificador("V3", "Câmara magnética", "250000000", { 4, 2, 2 }, 2, "1.5", 2, true),
	RefinadorMolecular        = modificador("V4", "Refinador molecular", "1000000000", { 4, 2, 3 }, 3, "1.3", 4, true),
	TunelCompressao           = modificador("N08", "Túnel de compressão", "4000000000", { 4, 3, 4 }, 4, "1.35", 4, true),
	ProcessadorTermico        = modificador("H3", "Processador térmico", "5000000000", { 4, 2, 3 }, 2, "1.85", 3, true),
	CatalisadorTermico        = modificador("N09", "Catalisador térmico", "5000000000000", { 2, 2, 2 }, 1, "3", 1, false),
	CamaraPlasma              = modificador("V5", "Câmara de plasma", "5000000000000", { 5, 4, 4 }, 2, "1.8", 3, true),
	LaserDuplo                = modificador("N10", "Laser duplo", "25000000000000", { 4, 2, 3 }, 2, "2.05", 2, true),
	Polarizador               = modificador("N11", "Polarizador", "250000000000000000000000000", { 3, 2, 3 }, 1, "2.2", 4, true),
	RessonadorPlasma          = modificador("N12", "Ressonador de plasma", "300000000000000", { 4, 2, 4 }, 2, "3", 2, true),
	RefinadorAtomico          = modificador("V6", "Refinador atômico", "5000000000000000", { 5, 5, 5 }, 3, "1.45", 4, true),
	AceleradorModular         = modificador("N13", "Acelerador modular", "40000000000000000", { 4, 1, 5 }, 4, "1.36", 4, true),
	TunelMolecular            = modificador("N14", "Túnel molecular", "150000000000000000", { 5, 4, 5 }, 3, "1.65", 3, true),
	ProcessadorParticulas     = modificador("H4", "Processador de partículas", "250000000000000000", { 4, 2, 4 }, 3, "1.38", 4, true),
	FeixeMolecular            = modificador("N15", "Feixe molecular", "500000000000000000", { 4, 3, 3 }, 1, "4.3", 1, true),
	CamaraQuantica            = modificador("V7", "Câmara quântica", "2500000000000000000", { 5, 4, 3 }, 2, "2.1", 3, true),
	CompressorAtomico         = modificador("N16", "Compressor atômico", "40000000000000000000", { 4, 2, 2 }, 2, "2.45", 2, true),
	CamaraFissao              = modificador("N17", "Câmara de fissão", "50", { 4, 4, 3 }, 1, "1.2", 2, true),
	NucleoAntimateria         = modificador("N18", "Núcleo de antimatéria", "50000", { 4, 3, 3 }, 1, "1.85", 1, true),
	RessonadorQuantico        = modificador("N19", "Ressonador quântico", "1500000000000000000000", { 5, 2, 2 }, 2, "3.1", 2, true),
	CamaraEstelar             = modificador("V8", "Câmara estelar", "5000000000000000000000", { 5, 5, 5 }, 3, "1.9", 3, true),
	AnelParticulas            = modificador("N20", "Anel de partículas", "750000", { 4, 3, 1 }, 1, "2.65", 1, true),
	LaserQuantico             = modificador("N21", "Laser quântico", "150", { 4, 2, 1 }, 1, "1.55", 3, true),
	AmplificadorFase          = modificador("N22", "Amplificador de fase", "6000000000000000000000000", { 4, 1, 5 }, 2, "2.95", 2, true),
	PulsoEstelar              = modificador("N23", "Pulso estelar", "150000", { 4, 5, 3 }, 1, "1.65", 2, true),
	RefinadorGalactico        = modificador("V9", "Refinador galáctico", "50000000000000000000000000", { 5, 3, 4 }, 3, "1.75", 4, true),
	AnelGravitacional         = modificador("N24", "Anel gravitacional", "100000000000000", { 4, 3, 2 }, 1, "2.8", 1, true),
	BobinaEstelar             = modificador("N25", "Bobina estelar", "4000000000000000000000000000", { 5, 4, 3 }, 2, "3", 2, true),
	TunelFase                 = modificador("N26", "Túnel de fase", "6000000000000000000000000000", { 4, 2, 5 }, 3, "1.95", 3, true),
	FeixeFotons               = modificador("N27", "Feixe de fótons", "7500000000000000000000000000", { 2, 1, 1 }, 1, "6.3", 1, false),
	RessonadorEstelar         = modificador("N28", "Ressonador estelar", "40000000000000000000000000000", { 4, 2, 3 }, 2, "3.5", 2, true),
	NucleoQuasar              = modificador("N29", "Núcleo de quasar", "100000000000000000000000000000", { 5, 3, 4 }, 1, "7.1", 1, true),
	CompressorGalactico       = modificador("N30", "Compressor galáctico", "600000000000000000000000000000", { 5, 3, 3 }, 2, "3", 2, true),
	TunelHorizonte            = modificador("N31", "Túnel de horizonte", "1500000000000000000000000000000", { 5, 5, 3 }, 3, "2.4", 3, true),
	FeixeSingularidade        = modificador("N32", "Feixe de singularidade", "4000000000000000000000000000000", { 1, 5, 2 }, 1, "6.5", 1, false),
	LaserGalactico            = modificador("N33", "Laser galáctico", "6000000000000000000000000000000", { 3, 1, 1 }, 1, "9.4", 1, true),
	PolarizadorCosmico        = modificador("N34", "Polarizador cósmico", "10000000000000000000000000000000", { 4, 2, 4 }, 1, "8.1", 1, true),
	RessonadorVacuo           = modificador("N35", "Ressonador de vácuo", "20000000000000000000000000000000", { 4, 2, 4 }, 2, "3.65", 2, true),
	NucleoHorizonte           = modificador("N36", "Núcleo de horizonte", "90000000000000000000000000000000", { 5, 5, 4 }, 1, "13", 1, true),
	CamaraSingularidade       = modificador("V10", "Câmara de singularidade", "250000000000000000000000000000000", { 5, 5, 5 }, 3, "2.7", 3, true),
	AmplificadorVacuo         = modificador("N37", "Amplificador de vácuo", "5000000000000000000000000000000000", { 4, 1, 5 }, 2, "3.2", 2, true),
	PulsoDimensional          = modificador("N38", "Pulso dimensional", "15000000000000000000000000000000000", { 4, 3, 2 }, 1, "9", 1, true),
	RessonadorDimensional     = modificador("N39", "Ressonador dimensional", "50000000000000000000000000000000000", { 5, 3, 3 }, 2, "4.55", 2, true),
	NucleoDimensional         = modificador("N40", "Núcleo dimensional", "250000000000000000000000000000000000", { 5, 5, 5 }, 1, "15", 1, true),
}

-- A progressao de preco e relativa a cada categoria; transportes e parede permanecem comuns.
for id,ajuste in require(script.Parent.AjustesHitbox) do catalogo[id].Blocos=table.clone(ajuste[2]) end
for id,reducao in require(script.Parent.ReducoesAlturaHitbox) do
	local blocos=table.clone(catalogo[id].Blocos)
	assert(blocos[2]>reducao,"Altura inválida para "..id)
	blocos[2]-=reducao
	catalogo[id].Blocos=blocos
end
local raridades = { "Comum", "Incomum", "Rara", "Épica", "Lendária", "Mítico" }
local grupos = { Soltador = {}, Modificador = {}, Vendedor = {} }
for _, item in catalogo do
	item.Raridade = "Comum"
	for _, componente in item.Componentes do
		if grupos[componente.Tipo] then table.insert(grupos[componente.Tipo], item); break end
	end
end
for _, grupo in grupos do
	table.sort(grupo, function(a, b)
		if #a.Preco ~= #b.Preco then return #a.Preco < #b.Preco end
		if a.Preco ~= b.Preco then return a.Preco < b.Preco end
		return a.Nome < b.Nome
	end)
	for i, item in grupo do
		local anterior = grupo[i - 1]
		item.Raridade = if anterior and anterior.Preco == item.Preco then anterior.Raridade
			else raridades[math.floor((i - 1) * #raridades / #grupo) + 1]
	end
end

catalogo.ElevadorVertical = {
	Nome = "Elevador vertical", Preco = "1000000000000", Blocos = {1, 2, 1},
	Raridade = "Comum", Vertical = true,
	Componentes = {
		{Tipo = "Transportador", Parte = "CorreiaEntrada", Velocidade = 6},
		{Tipo = "Transportador", Parte = "CorreiaSaida", Velocidade = 6},
		{Tipo = "Elevador", Sensor = "SensorEntrada", Velocidade = 6},
	},
}

local raridadesRenascimento = {"Despertar", "Avanço", "Apogeu", "Domínio", "Meridiano"}
for _, premio in require(script.Parent.RecompensasRenascimento) do
	local item
	if premio.Tipo == "Soltador" then
		item = mineradora("", "0", premio.Blocos, premio.Intervalo, premio.Valor)
	elseif premio.Tipo == "Vendedor" then
		item = fornalha("", "0", premio.Blocos, premio.Multiplicador)
	else
		item = modificador(premio.Codigo, premio.Nome, "0", premio.Blocos, #premio.Faixas, premio.Multiplicador, premio.LimiteUsos, true)
		local efeito = item.Componentes[2]
		efeito.Renascimento = true
		efeito.MultiplicadoresFaixas = premio.Faixas
	end
	item.Nome, item.Renascimento = premio.Nome, true
	item.Obtencao = "Renascimento"
	item.LoteRenascimento = premio.Lote
	item.Raridade = raridadesRenascimento[math.ceil(premio.Lote / 10)]
	catalogo[premio.Id] = item
end

local interpretarPreco = require(script.Parent.InterpretarInteiro)
local expansao = table.clone(require(script.Parent.ExpansaoMaquinas))
local adicionais = require(script.Parent.MaquinasLojaAdicionais)
table.move(adicionais, 1, #adicionais, #expansao + 1, expansao)
local receitas = {}
for _, peca in expansao do receitas[peca.Id] = peca.Receita end
local function profundidade(receita)
	local nivel = 1
	for _, id in receita do
		if receitas[id] then nivel = math.max(nivel, 1 + profundidade(receitas[id])) end
	end
	return nivel
end
local raridadesCraft = {"Forjada", "Composta", "Núcleo"}
local finais = {CM10 = true, CF10 = true, CX30 = true}
for _, peca in expansao do
	local item
	local preco = if peca.AntesDaAscensao or peca.AscensoesMinimas then assert(interpretarPreco(peca.Preco)) else peca.Preco
	if peca.Tipo == "Soltador" then
		item = mineradora("", preco, peca.Blocos, peca.Intervalo, peca.Valor)
	elseif peca.Tipo == "Vendedor" then
		item = fornalha("", preco, peca.Blocos, peca.Multiplicador)
	else
		item = modificador(peca.CodigoModificador, peca.Nome, preco, peca.Blocos, #peca.Faixas,
			peca.Multiplicador, peca.LimiteUsos, true)
		item.Componentes[2].MultiplicadoresFaixas = peca.Faixas
	end
	item.Nome, item.CodigoVisual = peca.Nome, peca.Codigo
	item.AntesDaAscensao, item.AscensoesMinimas = peca.AntesDaAscensao, peca.AscensoesMinimas
	if peca.TransicaoAscensao or peca.Obtencao == "Ascensão" then
item.Obtencao = "Ascensão"
item.TransicaoAscensao = peca.TransicaoAscensao
item.Raridade = peca.Raridade or "Ascensão"
elseif peca.Receita then
item.Receita, item.Obtencao = peca.Receita, "Craft"
local nivelProf = math.min(#raridadesCraft, profundidade(peca.Receita))
item.Raridade = peca.Raridade or (if finais[peca.Codigo] then "Convergente" else raridadesCraft[nivelProf])
else
		local digitos = #preco
		item.Raridade = if digitos >= 111 then "Elite" elseif digitos >= 81 then "Superior"
			elseif digitos >= 61 then "Singular" elseif digitos >= 46 then "Anômala" else "Exótica"
	end
	catalogo[peca.Id] = item
end
for id, variacao in require(script.Parent.AjustesAlturaV3) do
	local blocos = table.clone(catalogo[id].Blocos)
	blocos[2] += variacao
	assert(blocos[2] >= 1, "Altura inválida para " .. id)
	catalogo[id].Blocos = blocos
end
for id, medidas in require(script.Parent.DimensoesMaquinasV5) do
	local item = assert(catalogo[id], id)
	for eixo, medida in medidas[1] do
		assert(item.Blocos[eixo] == medida, "Dimensão anterior divergente: " .. id)
	end
	item.Blocos = medidas[2]
end
for id, medidas in require(script.Parent.DimensoesMineradorasV6) do
catalogo[id].Blocos = medidas[1]
end
for id, medidas in require(script.Parent.DimensoesMaquinasV7) do
local item = assert(catalogo[id], id)
for eixo, medida in medidas[1] do
assert(item.Blocos[eixo] == medida, "Dimensão V7 anterior divergente: " .. id)
end
item.Blocos = medidas[2]
end
require(script.Parent.BalanceamentoPreAscensao)(catalogo)
for _, item in catalogo do
  for _, comp in item.Componentes or {} do
    if comp.Tipo == "Soltador" and type(comp.Intervalo) == "number" then
      comp.Intervalo = math.max(0.01, math.floor(comp.Intervalo * 100 + 0.5) / 100)
    end
  end
end
return catalogo
