local r = require("./suporte/modelos")
local I, V, CF = r.Instance, r.Vector3, r.CFrame
local mundo = I.new("Workspace")
local terrenos = I.new("Folder"); terrenos.Name, terrenos.Parent = "Terrenos", mundo
local terreno = I.new("Model"); terreno.Parent = terrenos
terreno:SetAttribute("DonoUserId", 123)
terreno:SetAttribute("TerrenoId", 1)
local piso = I.new("Part"); piso.Name, piso.Size, piso.Parent = "Piso", V.new(48, 1, 48), terreno
local maquinas = I.new("Folder"); maquinas.Name, maquinas.Parent = "Maquinas", terreno
local minerios = I.new("Folder"); minerios.Name, minerios.Parent = "Minerios", terreno
local minerio = I.new("Part"); minerio.Parent = minerios
local modelos = I.new("Folder")
local parede = I.new("Model"); parede.Name, parede.Parent = "Parede1x1", modelos
local hitbox = I.new("Part"); hitbox.Name, hitbox.Size, hitbox.Parent = "HitboxConstrucao", V.one * 3, parede
local selo = parede:Clone(); selo.Name, selo.Parent = "Selo", modelos
local replicado = {ModelosMaquinas = modelos}
function replicado:WaitForChild(nome) return assert(self[nome]) end

local Players = {}
local dono = {UserId=123, Parent=Players, atributos={TerrenoId=1}}
function dono:GetAttribute(nome) return self.atributos[nome] end
function dono:SetAttribute(nome, valor) self.atributos[nome] = valor end
local tempo, tentativas, servico = 0, 0
local carregar, no = require("./suporte/carregador")({workspace=mundo, Instance=I, Vector3=V, CFrame=CF,
	Color3=r.Color3, Enum=r.Enum, typeof=r.typeof, os={clock=function() return tempo end}}, {Players=Players, ReplicatedStorage=replicado}, {
	["src/shared/CatalogoMaquinas"] = {
		Parede1x1={Nome="Parede", Preco="25", Blocos={1,1,1}, Componentes={}},
		Selo={Nome="Selo", Renascimento=true, Preco="0", Blocos={1,1,1}, Componentes={}},
	},
	["src/server/Construcao"] = {AplicarBlueprintAutomatico=function(...)
		tentativas += 1
		return servico:AplicarBlueprintAutomatico(...)
	end},
})
replicado.Shared = no("src/shared")
no("src/server/Construcao")
local manager = carregar("src/server/Data/DataManager")
local matriz = {1,0,0,0,1,0,0,0,1}
local registroAntigo = {MaquinaId="Parede1x1", Posicao={0,0,0}, Rotacao=matriz}
local blueprint = {Id="maior", Nome="Maior", ModoAutoDinheiro="Valor", AutoDinheiro="10", Pecas={
	{MaquinaId="Parede1x1", DeslocamentoInicial={0,0,0}, RotacaoInicial=matriz},
	{MaquinaId="Parede1x1", DeslocamentoInicial={60,0,0}, RotacaoInicial=matriz},
}}
local perfil = {Data={Dinheiro="100", Inventory={Parede1x1=4, Selo=0}, MaquinasColocadas={registroAntigo},
	Blueprints={blueprint}, BlueprintsExecutadosCiclo={}}, IsActive=function() return true end}
local dados = manager.RegistrarPerfil(dono, perfil)
servico = carregar("src/server/ServicoConstrucao").new()
assert(servico:Restaurar(dono))
local antiga = maquinas:GetChildren()[1]

local visitante = {UserId=456, Parent=Players}
local donoAtivo = manager.ObterDonoAtivo
manager.ObterDonoAtivo = function(jogador) return if jogador == visitante then dono else donoAtivo(jogador) end
servico:LimparJogador(visitante)
assert(servico._registrosPorMaquina[antiga].registro == registroAntigo)
manager.ObterDonoAtivo = donoAtivo

local function conferirOriginal()
	assert(antiga.Parent == maquinas and minerio.Parent == minerios and #maquinas:GetChildren() == 1)
	assert(perfil.Data.MaquinasColocadas[1] == registroAntigo and #perfil.Data.MaquinasColocadas == 1)
	assert(dados:ObterSaldo()=="100" and dados:ObterQuantidade("Parede1x1")==4)
	assert(next(perfil.Data.BlueprintsExecutadosCiclo)==nil and dados._recebido=="0")
end

local preparou, mensagem, captura = servico:PrepararBlueprint(dono, blueprint.Id)
assert(preparou, mensagem)
tempo += 10
assert(not servico:ColocarGrupoCopia(dono, captura.Token, {
	{Minimo=V.new(60,0,0), Rotacao=CF.identity}, {Minimo=V.new(63,0,0), Rotacao=CF.identity},
}))
conferirOriginal()

tempo += 10
local colocou, _, parcial = servico:ColocarGrupoCopia(dono, captura.Token, {
	{Minimo=V.new(6,0,0), Rotacao=CF.identity}, {Minimo=V.new(63,0,0), Rotacao=CF.identity},
})
assert(colocou and #parcial == 1 and antiga.Parent == maquinas)
assert(servico:Recolher(dono, parcial[1]))
conferirOriginal()

manager.ProcessarAutoBlueprintDinheiro(dono, dados)
assert(tentativas == 1)
conferirOriginal()
manager.ProcessarAutoBlueprintDinheiro(dono, dados)
assert(tentativas == 1, "O gatilho recusado deve esperar antes de repetir.")

local faltam = dados:AvaliarLiquidezBlueprint({{MaquinaId="Selo"}})
assert(faltam and not faltam.PodePagarTudo)
assert(not dados:AvaliarLiquidezBlueprint({{MaquinaId="Selo"}}, true).PodePagarTudo)

blueprint.Pecas[2].DeslocamentoInicial[1] = 3
local classeDados = getmetatable(dados)
local registrar = classeDados.RegistrarColocacao
local n = 0
classeDados.RegistrarColocacao = function(self, ...)
	n += 1
	if n == 2 then return false, "Falha simulada ao consumir a segunda peça." end
	return registrar(self, ...)
end
tempo += 10
manager.ProcessarAutoBlueprintDinheiro(dono, dados)
classeDados.RegistrarColocacao = registrar
assert(n == 2 and tentativas == 2)
conferirOriginal()

tempo += 10
manager.ProcessarAutoBlueprintDinheiro(dono, dados)
assert(tentativas == 3 and perfil.Data.BlueprintsExecutadosCiclo[blueprint.Id] == true)
assert(antiga.Parent == nil and #minerios:GetChildren() == 0 and #maquinas:GetChildren() == 2)
assert(#perfil.Data.MaquinasColocadas == 2 and dados:ObterSaldo()=="125" and dados:ObterQuantidade("Parede1x1")==2)
assert(dados._recebido == "25")
tempo += 10
manager.ProcessarAutoBlueprintDinheiro(dono, dados)
assert(tentativas == 3)

local maquinasAnteriores = maquinas:GetChildren()
local preparadoManual, erroManual, copiaManual = servico:PrepararBlueprint(dono, blueprint.Id)
assert(preparadoManual, erroManual)
tempo += 10
local substituiu, msgTroca = servico:ColocarGrupoCopia(dono, copiaManual.Token, {
	{Minimo=maquinasAnteriores[1]:GetAttribute("VolumeMinimo"), Rotacao=CF.identity},
	{Minimo=maquinasAnteriores[2]:GetAttribute("VolumeMinimo"), Rotacao=CF.identity},
})
assert(substituiu, msgTroca)
assert(maquinasAnteriores[1].Parent == nil and maquinasAnteriores[2].Parent == nil)
assert(#maquinas:GetChildren() == 2 and dados:ObterSaldo()=="125" and dados:ObterQuantidade("Parede1x1")==2)

local interpretar = carregar("src/shared/InterpretarInteiro")
for _, entrada in {"1234567", "1,234567M", "1.234567e6"} do assert(interpretar(entrada)=="1234567") end
local grande = "1" .. string.rep("0", 5308)
assert(interpretar("1e5308")==grande and interpretar(grande)==grande)
assert(interpretar("1e9999") and not interpretar("1e10000"))
print("BLUEPRINTS_AUTOMATICOS_OK: troca integral, falhas preservam fábrica e meta, Coop preserva vínculos, metas exatas.")
