local SoundService = game:GetService("SoundService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Configuracoes)

local Sons = {}

local clique  = "rbxasset://sounds/volume_slider.ogg"
local impacto = "rbxasset://sounds/impact_generic.mp3"
local salto   = "rbxasset://sounds/action_jump.mp3"
local metal   = "rbxassetid://9113132124"
local compra  = "rbxassetid://9119144736"
local premio  = "rbxassetid://3422389728"

-- Troque qualquer Id abaixo por um "rbxassetid://..." da Creator Store quando quiser personalizar.
Sons.Efeitos = {
-- Canal Interface (VolumeInterface)
Clique           = { Id = clique,  Grupo = "Interface", Volume = .20, Velocidade = 1.75, Variacao = .06, Intervalo = .05, Pool = 4 },
Aba              = { Id = clique,  Grupo = "Interface", Volume = .14, Velocidade = 2.15, Variacao = .05, Intervalo = .05, Pool = 3 },
AbrirJanela      = { Id = clique,  Grupo = "Interface", Volume = .13, Velocidade = 1.45, Variacao = .03, Intervalo = .08, Pool = 3 },
FecharJanela     = { Id = clique,  Grupo = "Interface", Volume = .11, Velocidade = 1.05, Variacao = .03, Intervalo = .08, Pool = 3 },
Alerta           = { Id = compra,  Grupo = "Interface", Volume = .24, Velocidade = 0.88, Variacao = .00, Intervalo = .20, Pool = 2 },
Recusa           = { Id = clique,  Grupo = "Interface", Volume = .30, Velocidade = 0.72, Variacao = .03, Intervalo = .25, Pool = 2 },

-- Canal Efeitos de Construção e Progresso (VolumeEfeitos)
Encaixe          = { Id = metal,   Grupo = "Efeitos",   Volume = .40, Velocidade = 1.22, Variacao = .05, Intervalo = .04, Pool = 5 },
EncaixeGrupo     = { Id = metal,   Grupo = "Efeitos",   Volume = .48, Velocidade = 0.86, Variacao = .03, Intervalo = .10, Pool = 3 },
Retirada         = { Id = metal,   Grupo = "Efeitos",   Volume = .30, Velocidade = 1.65, Variacao = .06, Intervalo = .05, Pool = 4 },
LimparPlot       = { Id = impacto, Grupo = "Efeitos",   Volume = .42, Velocidade = 0.72, Variacao = .02, Intervalo = .25, Pool = 2 },
Girar            = { Id = clique,  Grupo = "Efeitos",   Volume = .18, Velocidade = 2.35, Variacao = .07, Intervalo = .04, Pool = 3 },
Inclinar         = { Id = metal,   Grupo = "Efeitos",   Volume = .24, Velocidade = 2.10, Variacao = .04, Intervalo = .06, Pool = 3 },
Altura           = { Id = clique,  Grupo = "Efeitos",   Volume = .20, Velocidade = 1.85, Variacao = .02, Intervalo = .05, Pool = 3 },
Copiar           = { Id = salto,   Grupo = "Efeitos",   Volume = .16, Velocidade = 2.40, Variacao = .04, Intervalo = .10, Pool = 3 },
Desfazer         = { Id = metal,   Grupo = "Efeitos",   Volume = .26, Velocidade = 0.92, Variacao = .02, Intervalo = .08, Pool = 2 },
Refazer          = { Id = metal,   Grupo = "Efeitos",   Volume = .26, Velocidade = 1.42, Variacao = .02, Intervalo = .08, Pool = 2 },
Compra           = { Id = compra,  Grupo = "Efeitos",   Volume = .34, Velocidade = 1.10, Variacao = .05, Intervalo = .10, Pool = 3 },
Venda            = { Id = compra,  Grupo = "Efeitos",   Volume = .28, Velocidade = 1.48, Variacao = .06, Intervalo = .10, Pool = 3 },
Expansao         = { Id = impacto, Grupo = "Efeitos",   Volume = .50, Velocidade = 0.65, Variacao = .02, Intervalo = .25, Pool = 2, Reverb = true },
Motor            = { Id = metal,   Grupo = "Efeitos",   Volume = .24, Velocidade = 1.15, Variacao = .02, Intervalo = .08, Pool = 3 },
Craft            = { Id = premio,  Grupo = "Efeitos",   Volume = .38, Velocidade = 1.18, Variacao = .02, Intervalo = .20, Pool = 2 },
CraftConvergente = { Id = premio,  Grupo = "Efeitos",   Volume = .52, Velocidade = 0.92, Variacao = .00, Intervalo = .25, Pool = 2, Reverb = true },
Renascimento     = { Id = premio,  Grupo = "Efeitos",   Volume = .46, Velocidade = 1.00, Variacao = .00, Intervalo = .30, Pool = 2 },
Ascensao         = { Id = premio,  Grupo = "Efeitos",   Volume = .58, Velocidade = 0.72, Variacao = .00, Intervalo = .40, Pool = 2, Reverb = true },
Premio           = { Id = premio,  Grupo = "Efeitos",   Volume = .42, Velocidade = 1.00, Variacao = .02, Intervalo = .25, Pool = 2 },
}

local grupos = {}
local pools = {}
local ultimaVez = {}
local conexoes = {}
local comboEncaixe = 0
local ultimoEncaixe = 0

local function criarGrupo(nome, configId, jogador)
local grupo = Instance.new("SoundGroup")
grupo.Name = nome
grupo.Parent = SoundService
local function atualizar()
grupo.Volume = Config.Obter(jogador, configId) or 0.65
end
atualizar()
table.insert(conexoes, jogador:GetAttributeChangedSignal(configId):Connect(atualizar))
return grupo
end

function Sons.Iniciar(jogador)
if grupos.Efeitos then return end
grupos.Efeitos = criarGrupo("EfeitosMinersDreams", "VolumeEfeitos", jogador)
grupos.Interface = criarGrupo("InterfaceMinersDreams", "VolumeInterface", jogador)

for nome, efeito in Sons.Efeitos do
local grupo = grupos[efeito.Grupo] or grupos.Efeitos
local tamanhoPool = math.max(1, efeito.Pool or 2)
local lista = {}
for i = 1, tamanhoPool do
local som = Instance.new("Sound")
som.Name = nome .. "_" .. i
som.SoundId = efeito.Id
som.Volume = efeito.Volume
som.PlaybackSpeed = efeito.Velocidade
som.SoundGroup = grupo
if efeito.Reverb then
local rev = Instance.new("ReverbSoundEffect")
rev.DecayTime = 1.8
rev.WetLevel = -10
rev.DryLevel = 0
rev.Parent = som
end
som.Parent = grupo
lista[i] = som
end
pools[nome] = { Indice = 0, Sons = lista }
end
end

function Sons.Tocar(nome, opcoes)
local efeito = Sons.Efeitos[nome]
local pool = pools[nome]
if not efeito or not pool then return end
local grupo = grupos[efeito.Grupo] or grupos.Efeitos
if not grupo or grupo.Volume <= 0.001 then return end

local agora = os.clock()
local intervalo = (opcoes and opcoes.Intervalo) or efeito.Intervalo or 0
if intervalo > 0 and ultimaVez[nome] and (agora - ultimaVez[nome]) < intervalo then
return
end
ultimaVez[nome] = agora

pool.Indice = (pool.Indice % #pool.Sons) + 1
local som = pool.Sons[pool.Indice]

local vel = (opcoes and opcoes.Velocidade) or efeito.Velocidade or 1
if opcoes and opcoes.MultiplicadorPitch then
vel *= opcoes.MultiplicadorPitch
end
local variacao = (opcoes and opcoes.Variacao) or efeito.Variacao or 0
if variacao > 0 then
vel *= (1 + (math.random() * 2 - 1) * variacao)
end

som.Volume = (opcoes and opcoes.Volume) or efeito.Volume or 0.35
som.PlaybackSpeed = math.clamp(vel, 0.35, 3.5)
som.TimePosition = 0
som:Play()
end

-- Encaixe dinâmico: ajusta o peso pelo volume da máquina (em blocos) e aplica escala ascendente em sequência rápida.
function Sons.TocarEncaixe(volumeBlocos, quantidade)
local agora = os.clock()
if (quantidade or 1) > 1 then
comboEncaixe = 0
ultimoEncaixe = agora
Sons.Tocar("EncaixeGrupo")
return
end

if agora - ultimoEncaixe <= 0.55 then
comboEncaixe = math.min(comboEncaixe + 1, 8)
else
comboEncaixe = 0
end
ultimoEncaixe = agora

local vol = math.max(1, tonumber(volumeBlocos) or 4)
-- Peças pequenas (~1-4 blocos) soam mais agudas; peças grandes (~64-500+ blocos) soam mais graves e encorpadas.
local fatorTamanho = math.clamp(1.12 - math.log10(vol) * 0.16, 0.68, 1.12)
local fatorCombo = 1 + comboEncaixe * 0.03
Sons.Tocar("Encaixe", { MultiplicadorPitch = fatorTamanho * fatorCombo })
end

function Sons.TocarRetirada(emMassa)
Sons.Tocar(if emMassa then "LimparPlot" else "Retirada")
end

function Sons.TocarAltura(subindoOuTravou)
Sons.Tocar("Altura", { Velocidade = if subindoOuTravou then 2.05 else 1.55 })
end

function Sons.TocarVelocidade(nivel, maximo)
local frac = if (maximo or 1) > 0 then math.clamp((nivel or 0) / maximo, 0, 1) else 0
Sons.Tocar("Motor", { Velocidade = 0.85 + frac * 0.95 })
end

function Sons.Destruir()
for _, c in conexoes do c:Disconnect() end
table.clear(conexoes)
for _, grupo in grupos do grupo:Destroy() end
table.clear(grupos)
table.clear(pools)
table.clear(ultimaVez)
comboEncaixe = 0
ultimoEncaixe = 0
end

return Sons