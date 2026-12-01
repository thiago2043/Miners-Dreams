local fs = require("@lune/fs")
local serde = require("@lune/serde")
local r = require("./suporte/modelos")
local V, CF = r.Vector3, r.CFrame
local carregar = require("./suporte/carregador")({Vector3 = V, CFrame = CF, typeof = r.typeof}, {})
local catalogo = carregar("src/shared/CatalogoMaquinas")
local dimensoes = carregar("src/shared/DimensoesMaquinasV5")
local reservas = carregar("src/shared/DimensoesMineradorasV6")
local migracao = carregar("src/server/Data/MigracaoHitboxes")
local migracaoCatalogo = carregar("src/server/Data/MigracaoCatalogo")
local volume = carregar("src/shared/VolumeConstrucao")
local inteiro = carregar("src/shared/InteiroGrande")
local grade = carregar("src/shared/Medidas").Bloco
local redimensionar = require("../modelos/redimensionar_maquinas")
local mapa = serde.decode("json", fs.readFile("default.project.json")).tree.ReplicatedStorage.ModelosMaquinas
local origens = {}

local function ultimo(item) return item.Componentes[#item.Componentes] end
local function incluir(grupo, ordem, x, y, z)
	origens[grupo] = origens[grupo] or {}
	table.insert(origens[grupo], {ordem, x * y * z})
end

for _, item in catalogo do
	local componente = ultimo(item)
	if not componente or (componente.Tipo ~= "Soltador" and componente.Tipo ~= "Vendedor") then continue end
	local origem = item.Obtencao or (if item.AscensoesMinimas then "Loja pós-Ascensão" else "Loja")
	local ordem = if origem == "Craft" then (if componente.Minerio then componente.Minerio.Valor else componente.Multiplicador)
		elseif item.LoteRenascimento then tostring(item.LoteRenascimento) else item.Preco
	incluir(origem .. "/" .. componente.Tipo, ordem, table.unpack(item.Blocos))
end

for _, item in serde.decode("json", fs.readFile("modelos/ascensao/modelos.json")) do
	if item.categoria == "Modificadores" then continue end
	incluir("Projeto " .. item.origem .. "/" .. item.categoria, item.codigo:sub(-2), table.unpack(item.blocos))
	local modelo = r.deserializeModel(fs.readFile(item.arquivo))[1]
	local largura, comprimento, altura = table.unpack(item.blocos)
	assert(modelo.HitboxConstrucao.Size == V.new(largura, altura, comprimento) * grade, item.id)
end

for nome, lista in origens do
	table.sort(lista, function(a, b) return inteiro.menor(a[1], b[1]) end)
	local subidas, descidas = false, false
	for i = 2, #lista do
		subidas = subidas or lista[i][2] > lista[i - 1][2]
		descidas = descidas or lista[i][2] < lista[i - 1][2]
	end
	assert(subidas and descidas, nome)
	local janela = math.ceil(#lista / 3)
	local function media(inicio, fim)
		local soma = 0
		for i = inicio, fim do soma += lista[i][2] end
		return soma / (fim - inicio + 1)
	end
	local inicio, meio, fim = media(1, janela), media(janela + 1, janela * 2), media(janela * 2 + 1, #lista)
	assert(inicio < meio and meio < fim, nome)
	print(string.format("%s | %.1f → %.1f → %.1f blocos³", nome, inicio, meio, fim))
end

local total, rotacoes = 0, {}
for x = 0, 3 do for y = 0, 3 do for z = 0, 3 do
	local rotacao = CF.Angles(x * math.pi/2, y * math.pi/2, z * math.pi/2)
	local repetida = false
	for _, r0 in rotacoes do
		if (r0.XVector-rotacao.XVector).Magnitude < .001 and (r0.YVector-rotacao.YVector).Magnitude < .001 then repetida = true; break end
	end
	if not repetida then table.insert(rotacoes, rotacao) end
end end end
assert(#rotacoes == 24)

for id, medidas in dimensoes do
	total += 1
	local modelo = r.deserializeModel(fs.readFile(mapa[id]["$path"]))[1]
	local antiga, v5 = V.new(table.unpack(medidas[1])) * grade, V.new(table.unpack(medidas[2])) * grade
	local nova = V.new(table.unpack(catalogo[id].Blocos)) * grade
	local escala = modelo:GetAttribute("EscalaUniforme")
	assert(modelo.HitboxConstrucao.Size == nova and escala and escala > 0 and escala <= 1, id)
	assert(nova.Y == v5.Y and nova.X <= v5.X and nova.Z <= v5.Z, id)
	local lado = if ultimo(catalogo[id]).Tipo == "Soltador" then 1 else -1
	if lado == 1 then
		local saida = modelo:FindFirstChild("SaidaMinerio", true)
		local p = modelo.HitboxConstrucao.CFrame:PointToObjectSpace((saida.Parent.CFrame*saida.CFrame).Position)
		assert(p.Z - nova.Z/2 >= grade/4 and p.Y + nova.Y/2 > grade*(1.25/4 + .125), id)
		assert(not modelo:FindFirstChild("DutoDeSaida") and not modelo:FindFirstChild("BocalDeSaida"), id)
	end
	for _, rotacao in rotacoes do
		local rot = {select(4, rotacao:GetComponents())}
		local centro0, ocupado0 = volume.CalcularVolume(rotacao, antiga)
		local centroV5, ocupadoV5 = volume.CalcularVolume(rotacao, v5)
		local centro1, ocupado1 = volume.CalcularVolume(rotacao, nova)
		local min0 = V.new(21, 24, 27)
		local peca = {MaquinaId = id, Posicao = {min0.X, min0.Y, min0.Z}, Rotacao = rot}
		local blueprint = {Pecas = {
			{MaquinaId = id, DeslocamentoInicial = {0, 0, 0}, RotacaoInicial = rot},
			{MaquinaId = "Esteira2x2", DeslocamentoInicial = {18, 0, 0}, RotacaoInicial = rot},
		}}
		local antes = {VersaoHitboxes = 4, MaquinasColocadas = {peca}, Blueprints = {blueprint}}
		local depois = migracao.Preparar(antes)
		local min1 = V.new(table.unpack(depois.MaquinasColocadas[1].Posicao))
		local backupV6 = depois.BackupHitboxesV6.MaquinasColocadas[1]
		assert((backupV6 ~= nil) == (reservas[id] ~= nil), id)
		local minV5 = if backupV6 then V.new(table.unpack(backupV6.Posicao)) else min1
		local deltaMax = min0 + ocupado0 - (min1 + ocupado1)
		assert(min1.X >= min0.X and min1.Y >= min0.Y and min1.Z >= min0.Z
			and deltaMax.X >= 0 and deltaMax.Y >= 0 and deltaMax.Z >= 0, id)
		local frente0 = min0 + centro0 + rotacao:VectorToWorldSpace(V.new(0, -antiga.Y/2, lado*antiga.Z/2))
		local frenteV5 = minV5 + centroV5 + rotacao:VectorToWorldSpace(V.new(0, -v5.Y/2, lado*v5.Z/2))
		assert((frente0 - frenteV5).Magnitude < .001, id)
		local recuo = min1 - minV5
		local espaco = ocupadoV5 - ocupado1
		for _, eixo in {"X", "Y", "Z"} do assert(recuo[eixo] >= 0 and recuo[eixo] <= espaco[eixo], id) end
		local rel = V.new(table.unpack(depois.Blueprints[1].Pecas[2].DeslocamentoInicial))
		assert((min0 + centro0 + V.new(18, 0, 0) - (min1 + centro1 + rel)).Magnitude < .001, id)
		assert(depois.BackupHitboxesV5.MaquinasColocadas[1].Posicao[1] == min0.X, id)
		assert(migracao.Preparar(depois) == depois and antes.VersaoHitboxes == 4, id)
		assert(migracaoCatalogo.Preparar(depois).BackupHitboxesV5.MaquinasColocadas[1], id)
		if backupV6 then assert(migracaoCatalogo.Preparar(depois).BackupHitboxesV6.MaquinasColocadas[1], id) end
	end
end

local function peca(modelo, nome, tamanho, pose)
	local p = r.Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Parent = nome, tamanho, pose, modelo
	return p
end

for _, mineradora in {true, false} do
	local modelo = r.Instance.new("Model")
	local caixa = peca(modelo, "HitboxConstrucao", V.new(12, 12, 12), CF.new(0, 6, 0))
	local base = peca(modelo, "BaseModelo", V.new(6, .4, 6), CF.new(0, .2, if mineradora then 0 else -3))
	modelo.PrimaryPart = base
	local suporte = peca(modelo, "Suporte", V.new(2, 4, 2), CF.new(0, 2, 1))
	local rotor = peca(modelo, "Rotor", V.new(1, 3, 3),
		CF.new(0, 4, 1) * CF.Angles(.25, .4, .2))
	local tamanho, posicao, orientacao = rotor.Size, rotor.CFrame.Position - suporte.CFrame.Position, rotor.CFrame.Rotation
	local fixas = {}
	local saida
	if mineradora then
		saida = r.Instance.new("Attachment")
		saida.Name, saida.CFrame, saida.Parent = "SaidaMinerio", CF.new(0, 2, 7.5), base
	else
		fixas = {
			peca(modelo, "BandejaEntrada", V.new(6, .2, 6), CF.new(0, .85, -3)),
			peca(modelo, "SensorEntrada", V.new(6, 1, 6), CF.new(0, 1.45, -3)),
			peca(modelo, "BercoDaBandeja", V.new(6, .4, 6), CF.new(0, .6, -3)),
		}
	end
	local portaAntes = if saida then base.CFrame * saida.CFrame else nil
	local poses, tamanhos = {}, {}
	for i, parte in fixas do poses[i], tamanhos[i] = parte.CFrame, parte.Size end
	local medidas = {{4, 4, 4}, {4, 2, 3}}
	assert(redimensionar.Aplicar(modelo, medidas) and not redimensionar.Aplicar(modelo, medidas))
	assert(caixa.Size == (if mineradora then V.new(3, 6, 3) else V.new(12, 6, 9))
		and rotor.CFrame.Rotation == orientacao)
	assert((rotor.Size - tamanho*.5).Magnitude < .001)
	assert((rotor.CFrame.Position - suporte.CFrame.Position - posicao*.5).Magnitude < .001)
	for i, parte in fixas do assert(parte.CFrame == poses[i] and parte.Size == tamanhos[i]) end
	if saida then
		local frente = V.new(0, 0, 6)
		local esperado = frente + (portaAntes.Position-frente)*.5
		assert(((base.CFrame * saida.CFrame).Position - esperado).Magnitude < .001)
	end
end
print("DIMENSOES_MAQUINAS_OK", total, "modelos ativos, 24 rotações, encaixes, blueprints e backup.")
