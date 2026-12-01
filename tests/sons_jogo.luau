local ui = require("./suporte/interface")
local servico = ui.NovaInstancia("SoundService")
local reproducoes = {}
local function instancia(classe)
	local obj, atributos = ui.NovaInstancia(classe), {}
	function obj:SetAttribute(nome, valor) atributos[nome] = valor end
	function obj:GetAttribute(nome) return atributos[nome] end
	if classe == "Sound" then
		function obj:Play()
			assert(self.TimePosition == 0 and self.SoundGroup.Volume > 0)
			table.insert(reproducoes, self.Name)
		end
	end
	return obj
end

local agora = 0
local carregar = require("./suporte/carregador")({Instance={new=instancia},
	typeof=function(v) return if type(v)=="table" and v.ClassName then "Instance" else typeof(v) end,
	os={clock=function() return agora end}}, {SoundService=servico})
local Sons = carregar("src/client/SonsJogo")
local Config = carregar("src/shared/Configuracoes")
local volume, mudou = nil, ui.Sinal()
local jogador = {GetAttribute=function() return volume end, GetAttributeChangedSignal=function() return mudou end}
Sons.Tocar("Encaixe")
assert(#reproducoes == 0)
Sons.Iniciar(jogador)
Sons.Iniciar(jogador)
local grupo = servico:GetChildren()[1]
assert(#servico:GetChildren()==1 and #grupo:GetChildren()==7 and grupo.Volume==.65)
assert(Config.NormalizarOpcao("VolumeEfeitos", 1.5)==nil)

local clicou = 0
local botao = carregar("src/client/Botao").new(instancia("Frame"), "Teste", function() clicou += 1 end)
botao:ObterInstancia().Activated:Fire()
assert(clicou==0 and #reproducoes==0)
botao:DefinirDisponivel(true)
botao:ObterInstancia().Activated:Fire()
assert(clicou==1 and reproducoes[1]=="Clique")

for segundo = 0, 10 do
	agora = segundo
	Sons.Tocar("Recebimento")
end
assert(#reproducoes==4 and reproducoes[4]=="Recebimento")
assert(#grupo:GetChildren()==7, "A reprodução deve reutilizar as instâncias.")
volume = 0; mudou:Fire()
Sons.Tocar("Compra")
assert(grupo.Volume==0 and #reproducoes==4)
volume = .5; mudou:Fire()
Sons.Tocar("Compra")
assert(grupo.Volume==.5 and reproducoes[5]=="Compra")
Sons.Destruir()
Sons.Tocar("Compra")
assert(grupo.destruido and not mudou.conexoes[1].ativa and #reproducoes==5)
print("SONS_JOGO_OK: cliques válidos, volume, silêncio, intervalo de vendas, reuso e limpeza.")
