local Shared=game:GetService("ReplicatedStorage").Shared
local ajustes=require(Shared.AjustesHitbox)
local reducoes=require(Shared.ReducoesAlturaHitbox)
local variacoes=require(Shared.AjustesAlturaV3)
local dimensoesV5=require(Shared.DimensoesMaquinasV5)
local dimensoesV6=require(Shared.DimensoesMineradorasV6)
local dimensoesV7=require(Shared.DimensoesMaquinasV7)
local catalogo=require(Shared.CatalogoMaquinas)
local Volume=require(Shared.VolumeConstrucao)
local bloco=require(Shared.Medidas).Bloco
local M={}

local v3Originais = {
RefinadorCobre=true, CamaraPlasma=true, RessonadorQuantico=true,
MorsaDeCromo=true, DutoDeHidrogenio=true, ReatorDeZinco=true,
TamborDeSeparacao=true, PrismaDeFluorita=true, TrilhoDeHafnio=true,
MalhaDeSilicio=true, InversorDeFluxo=true, DifusorDeHelio=true,
LimiarDeIridio=true, CicatrizDePlasma=true, EstacaoDePenumbra=true,
DivisorDeMarfim=true, PortalDeVanAllen=true, MineradoraCriogenica=true,
EscavadoraEstratos=true, EscavadoraDeCaldeira=true, FornalhaArcoSolar=true,
FornalhaEspelhoFundido=true, MineradoraPlasma=true, MineradoraAtomica=true,
MineradoraPeriastro=true, MineradoraParalaxe=true, FornalhaQuantica=true,
FornalhaArQuente=true, FornalhaContrafluxo=true, FornalhaNacar=true,
FornalhaLimitePolar=true, RessonadorVacuo=true,
}

local function copiar(v)
if type(v)~="table" then return v end
local n={}; for k,x in v do n[k]=copiar(x) end; return n
end
local novos={}
for id,reducao in reducoes do
local depois=table.clone(if dimensoesV5[id] then dimensoesV5[id][1] elseif dimensoesV7[id] then dimensoesV7[id][1] else catalogo[id].Blocos)
depois[2]-=variacoes[id] or 0
local antes=table.clone(depois); antes[2]+=reducao
novos[id]={antes,depois}
end
local alteracoesV3={}
local alteracoesV4={}
for id,variacao in variacoes do
local depois=if dimensoesV5[id] then dimensoesV5[id][1] elseif dimensoesV7[id] then dimensoesV7[id][1] else catalogo[id].Blocos
local antes=table.clone(depois); antes[2]-=variacao
if v3Originais[id] then
alteracoesV3[id]={antes,depois}
else
alteracoesV4[id]={antes,depois}
end
end
local alteracoesV5={}
for id, medidas in dimensoesV5 do
local anterior, novo = table.unpack(medidas)
local componentes = catalogo[id].Componentes
-- Mantém fixa a face de saída da mineradora ou a da bandeja da fornalha.
local lado = if componentes[#componentes].Tipo == "Soltador" then 1 else -1
local centro = Vector3.new(0, novo[2]-anterior[2], lado*(anterior[3]-novo[3]))*bloco/2
alteracoesV5[id] = {anterior, novo, centro}
end
local alteracoesV6={}
for id, medidas in dimensoesV6 do
local dimensoes, centro = table.unpack(medidas)
alteracoesV6[id] = {dimensoesV5[id][2], dimensoes, Vector3.new(centro[1], 0, centro[2])}
end
local alteracoesV7={}
for id, medidas in dimensoesV7 do
local anterior, novo, centro = table.unpack(medidas)
alteracoesV7[id] = {anterior, novo, Vector3.new(centro[1], centro[2], centro[3])}
end
local function centroLocal(a)
return a[3] or Vector3.new(a[1][1]-a[2][1],-(a[1][2]-a[2][2]),0)*bloco/2
end
local function deslocamento(tabela,id,rotacao)
local a=tabela[id]; if not a then return Vector3.zero end
local antiga,nova=Vector3.new(table.unpack(a[1]))*bloco,Vector3.new(table.unpack(a[2]))*bloco
local ea=Volume.CalcularVolume(rotacao,antiga)
local en=Volume.CalcularVolume(rotacao,nova)
return ea-en+rotacao:VectorToWorldSpace(centroLocal(a))
end
function M.Deslocamento(id,rotacao) return deslocamento(ajustes,id,rotacao) end
local function naGrade(v)
return Vector3.new(math.round(v.X/bloco),math.round(v.Y/bloco),math.round(v.Z/bloco))*bloco
end
local function centro(tabela,id,r)
local a=tabela[id]; if not a then return Vector3.zero end
if tabela==alteracoesV6 or tabela==alteracoesV7 then
local ea=Volume.CalcularVolume(r,Vector3.new(table.unpack(a[1]))*bloco)
local en=Volume.CalcularVolume(r,Vector3.new(table.unpack(a[2]))*bloco)
return en-ea+naGrade(deslocamento(tabela,id,r))
end
return r:VectorToWorldSpace(centroLocal(a))
end
local function ajustar(tabela,p,posicao,rotacao)
if not tabela[p.MaquinaId] then return end
local r=CFrame.new(0,0,0,table.unpack(p[rotacao]))
local d=naGrade(deslocamento(tabela,p.MaquinaId,r))
for i,eixo in {"X","Y","Z"} do p[posicao][i]+=d[eixo] end
end
local function migrar(dados,tabela,versao,chaveBackup)
local novo=copiar(dados)
local backup={MaquinasColocadas={},Blueprints={}}
novo[chaveBackup]=novo[chaveBackup] or backup
for i,p in novo.MaquinasColocadas or {} do
if tabela[p.MaquinaId] then table.insert(backup.MaquinasColocadas,{Indice=i,Posicao=table.clone(p.Posicao)}) end
ajustar(tabela,p,"Posicao","Rotacao")
end
for indice,b in novo.Blueprints or {} do
local origem=Vector3.zero
local anteriores={}
for i,p in b.Pecas do
local d=centro(tabela,p.MaquinaId,CFrame.new(0,0,0,table.unpack(p.RotacaoInicial)))
if i==1 then origem=d end
if d~=origem then table.insert(anteriores,{Indice=i,DeslocamentoInicial=table.clone(p.DeslocamentoInicial)}) end
for j,eixo in {"X","Y","Z"} do p.DeslocamentoInicial[j]+=d[eixo]-origem[eixo] end
end
if #anteriores>0 then table.insert(backup.Blueprints,{Indice=indice,Pecas=anteriores}) end
end
novo.VersaoHitboxes=versao
return novo
end
function M.Preparar(dados)
local atual=dados.VersaoHitboxes or 0
if atual<1 then dados=migrar(dados,ajustes,1,"BackupHitboxes") end
if atual<2 then dados=migrar(dados,novos,2,"BackupHitboxesV2") end
if atual<3 then dados=migrar(dados,alteracoesV3,3,"BackupHitboxesV3") end
if atual<4 then dados=migrar(dados,alteracoesV4,4,"BackupHitboxesV4") end
if atual<5 then dados=migrar(dados,alteracoesV5,5,"BackupHitboxesV5") end
if atual<6 then dados=migrar(dados,alteracoesV6,6,"BackupHitboxesV6") end
if atual<7 then dados=migrar(dados,alteracoesV7,7,"BackupHitboxesV7") end
return dados
end
return M
