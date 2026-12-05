local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalogo = require(Shared.CatalogoMaquinas)
local Upgrades = require(Shared.Upgrades)
local InterpretarInteiro = require(Shared.InterpretarInteiro)
local RegraRecompensas = require(Shared.RegraRecompensas)

local DataManager = require(ServerScriptService.Data.DataManager)
local Template = require(ServerScriptService.Data.Template)
local ReinicioProgresso = require(ServerScriptService.Data.ReinicioProgresso)
local ExpansaoPlot = require(ServerScriptService:WaitForChild("ExpansaoPlot"))
local Historico = require(ServerScriptService:WaitForChild("HistoricoProgresso"))

local reinicioTotal = ReinicioProgresso.new(Template, { "NomeJogador" })
local reinicioCiclo = ReinicioProgresso.new(Template, {
  "Blueprints", "AutoBlueprintAtivo", "RecompensasReencarnacao", "ExpansaoPlot",
  "Recordes", "Monitoramento", "NomeJogador", "GeracaoProgresso", "Configuracoes",
  "Atalhos", "Janelas", "Tutorial", "Reencarnacoes", "Vidas", "Ascensoes",
  "Transicoes", "RecompensasAscensao", "Coop",
})

local avisoRemote = ReplicatedStorage:FindFirstChild("AvisoAdministracao")
if not avisoRemote then
  avisoRemote = Instance.new("RemoteEvent")
  avisoRemote.Name = "AvisoAdministracao"
  avisoRemote.Parent = ReplicatedStorage
end

local backupsReset = {}
local historicoJogadores = {}
local cacheNomes = {}
local okStore, storeHistorico = pcall(function()
  return DataStoreService:GetDataStore("MinersDreams_HistoricoJogadoresADM_v1")
end)
if not okStore then storeHistorico = nil end

local function copiarProfundo(valor)
  if type(valor) ~= "table" then return valor end
  local novo = {}
  for k, v in valor do novo[k] = copiarProfundo(v) end
  return novo
end

local function registrarJogadorMemoria(userId, nome, displayName, instante)
  if type(userId) ~= "number" or userId <= 0 or userId % 1 ~= 0 then return end
  local chave = tostring(userId)
  local anterior = historicoJogadores[chave]
  historicoJogadores[chave] = {
    UserId = userId,
    Nome = if type(nome) == "string" and nome ~= "" then nome elseif anterior then anterior.Nome else ("UserId " .. userId),
    DisplayName = if type(displayName) == "string" and displayName ~= "" then displayName elseif anterior then anterior.DisplayName else nil,
    UltimoAcesso = math.max(instante or os.time(), anterior and anterior.UltimoAcesso or 0),
  }
  if type(nome) == "string" and nome ~= "" then
    cacheNomes[userId] = nome
  end
end

local function salvarJogadorHistorico(jogador)
  local agora = os.time()
  registrarJogadorMemoria(jogador.UserId, jogador.Name, jogador.DisplayName, agora)
  if not storeHistorico then return end
  task.spawn(function()
    pcall(function()
      storeHistorico:UpdateAsync("Lista", function(atual)
        local tabela = if type(atual) == "table" then atual else {}
        tabela[tostring(jogador.UserId)] = {
          UserId = jogador.UserId,
          Nome = jogador.Name,
          DisplayName = jogador.DisplayName,
          UltimoAcesso = agora,
        }
        -- Mantem os 200 jogadores mais recentes
        local itens = {}
        for k, reg in tabela do
          if type(reg) == "table" and type(reg.UserId) == "number" then
            table.insert(itens, { Chave = k, Tempo = reg.UltimoAcesso or 0 })
          end
        end
        if #itens > 200 then
          table.sort(itens, function(a, b) return a.Tempo > b.Tempo end)
          for i = 201, #itens do tabela[itens[i].Chave] = nil end
        end
        return tabela
      end)
    end)
  end)
end

-- Carrega historico salvo no boot e observa entradas
task.spawn(function()
  if storeHistorico then
    local ok, dados = pcall(function() return storeHistorico:GetAsync("Lista") end)
    if ok and type(dados) == "table" then
      for _, reg in dados do
        if type(reg) == "table" and type(reg.UserId) == "number" then
          registrarJogadorMemoria(reg.UserId, reg.Nome, reg.DisplayName, reg.UltimoAcesso or 0)
        end
      end
    end
  end
  for _, p in Players:GetPlayers() do
    salvarJogadorHistorico(p)
  end
end)
Players.PlayerAdded:Connect(salvarJogadorHistorico)

local function resolverNomePorId(userId)
  local p = Players:GetPlayerByUserId(userId)
  if p then
    cacheNomes[userId] = p.Name
    return p.Name, p.DisplayName
  end
  local reg = historicoJogadores[tostring(userId)]
  if reg and type(reg.Nome) == "string" and not reg.Nome:match("^UserId ") then
    return reg.Nome, reg.DisplayName
  end
  if cacheNomes[userId] then
    return cacheNomes[userId], nil
  end
  local ok, nome = pcall(Players.GetNameFromUserIdAsync, Players, userId)
  if ok and type(nome) == "string" and nome ~= "" then
    cacheNomes[userId] = nome
    registrarJogadorMemoria(userId, nome, nil, reg and reg.UltimoAcesso or 0)
    return nome, nil
  end
  return "UserId " .. tostring(userId), nil
end

local function ehAdmin(jogador)
  if not jogador or jogador.Parent ~= Players then return false end
  if jogador:GetAttribute("Administrador") == true then return true end
  local mod = ServerScriptService:FindFirstChild("PermissaoAdministracao")
  if mod and mod:IsA("ModuleScript") then
    local ok, perm = pcall(require, mod)
    if ok then
      if type(perm) == "function" then
        local ok2, res = pcall(perm, jogador)
        if ok2 and res == true then return true end
      elseif type(perm) == "table" then
        for _, fn in { "EhAdministrador", "Permitido", "Verificar", "PodeAdministrar", "Autorizado" } do
          if type(perm[fn]) == "function" then
            local ok2, res = pcall(perm[fn], jogador)
            if ok2 and res == true then return true end
          end
        end
      end
    end
  end
  return false
end

local function acharTerreno(userId)
  local terrenos = workspace:FindFirstChild("Terrenos")
  if not terrenos then return nil end
  for _, t in terrenos:GetChildren() do
    if t:GetAttribute("DonoUserId") == userId then return t end
  end
  return nil
end

local function limparFisicoTerreno(terreno, incluirMaquinas)
  if not terreno then return 0 end
  local removidos = 0
  local minerios = terreno:FindFirstChild("Minerios")
  if minerios then
    for _, m in minerios:GetChildren() do
      m:Destroy()
      removidos += 1
    end
  end
  if incluirMaquinas then
    local maquinas = terreno:FindFirstChild("Maquinas")
    if maquinas then
      for _, m in maquinas:GetChildren() do m:Destroy() end
    end
  end
  return removidos
end

local function obterAlvoOnline(userId)
  if type(userId) ~= "number" or userId <= 0 or userId % 1 ~= 0 then
    return nil, nil, "UserId invalido."
  end
  local alvo = Players:GetPlayerByUserId(userId)
  if not alvo then
    return nil, nil, "Jogador precisa estar online neste servidor."
  end
  local dados = DataManager.ObterDados(alvo)
  if not dados or not dados:EstaAtivo() then
    return nil, nil, "Perfil do jogador ainda nao esta ativo."
  end
  return alvo, dados, nil
end

local function aplicarExpansaoTerreno(userId, nivel)
  local terreno = acharTerreno(userId)
  if terreno then
    pcall(ExpansaoPlot.Aplicar, terreno, nivel)
  end
end

local function devolverPlotParaEstoque(dados, userId, apenasPermanentes)
  local d = dados._perfil.Data
  local recolhidas = 0
  d.Inventory = d.Inventory or {}
  d.InventarioPersonalizado = d.InventarioPersonalizado or {}
  for _, reg in d.MaquinasColocadas or {} do
    local id = type(reg) == "table" and reg.MaquinaId
    local item = id and Catalogo[id]
    if item and (not apenasPermanentes or item.Obtencao ~= nil) then
      d.Inventory[id] = (d.Inventory[id] or 0) + 1
      if type(reg.Modificacoes) == "table" and next(reg.Modificacoes) ~= nil then
        d.InventarioPersonalizado[id] = d.InventarioPersonalizado[id] or {}
        table.insert(d.InventarioPersonalizado[id], copiarProfundo(reg.Modificacoes))
      end
      recolhidas += 1
    end
  end
  d.MaquinasColocadas = {}
  limparFisicoTerreno(acharTerreno(userId), true)
  return recolhidas
end

local function entregarRecompensasAteCiclo(d, ateCiclo)
  d.Inventory = d.Inventory or {}
  d.RecompensasReencarnacao = d.RecompensasReencarnacao or {}
  local limite = math.min(math.max(0, ateCiclo), 50)
  for ciclo = 1, limite do
    for _, premio in RegraRecompensas.Garantidas(ciclo) do
      local atual = d.RecompensasReencarnacao[premio.Id]
      if not atual or (atual.Quantidade or 0) < 1 then
        d.RecompensasReencarnacao[premio.Id] = { Quantidade = 1 }
        d.Inventory[premio.Id] = math.max(d.Inventory[premio.Id] or 0, 1)
      end
    end
  end
end

local Servico = {}

function Servico:ObterHistoricoJogadores(admin, idsExtras)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  for _, p in Players:GetPlayers() do
    registrarJogadorMemoria(p.UserId, p.Name, p.DisplayName, os.time())
  end
  if type(idsExtras) == "table" then
    local resolvidosAgora = 0
    for _, rawId in idsExtras do
      local uid = tonumber(rawId)
      if uid and uid > 0 and uid % 1 == 0 then
        local chave = tostring(uid)
        if not historicoJogadores[chave] or historicoJogadores[chave].Nome:match("^UserId ") then
          if resolvidosAgora < 25 then
            resolverNomePorId(uid)
            resolvidosAgora += 1
          else
            registrarJogadorMemoria(uid, nil, nil, 0)
          end
        end
      end
    end
  end

  local lista = {}
  for _, reg in historicoJogadores do
    local p = Players:GetPlayerByUserId(reg.UserId)
    table.insert(lista, {
      UserId = reg.UserId,
      Nome = if p then p.Name else reg.Nome,
      DisplayName = if p then p.DisplayName else reg.DisplayName,
      UltimoAcesso = if p then os.time() else (reg.UltimoAcesso or 0),
      Online = p ~= nil,
    })
  end
  table.sort(lista, function(a, b)
    if a.Online ~= b.Online then return a.Online end
    if a.UltimoAcesso ~= b.UltimoAcesso then return a.UltimoAcesso > b.UltimoAcesso end
    return (a.Nome or "") < (b.Nome or "")
  end)
  return true, lista
end

function Servico:ResolverJogador(admin, consulta)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local limpo = tostring(consulta or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if limpo == "" then return false, "Digite o nome do jogador ou UserId." end

  local num = tonumber(limpo)
  if num and num > 0 and num % 1 == 0 and limpo:match("^%d+$") then
    local nome, disp = resolverNomePorId(num)
    return true, { UserId = num, Nome = nome, DisplayName = disp, Online = Players:GetPlayerByUserId(num) ~= nil }
  end

  local alvoLower = limpo:lower()
  local parcial = nil

  for _, p in Players:GetPlayers() do
    local n, d = p.Name:lower(), p.DisplayName:lower()
    if n == alvoLower or d == alvoLower then
      return true, { UserId = p.UserId, Nome = p.Name, DisplayName = p.DisplayName, Online = true }
    end
    if not parcial and (n:find(alvoLower, 1, true) or d:find(alvoLower, 1, true)) then
      parcial = { UserId = p.UserId, Nome = p.Name, DisplayName = p.DisplayName, Online = true }
    end
  end

  for _, reg in historicoJogadores do
    local n = (reg.Nome or ""):lower()
    local d = (reg.DisplayName or ""):lower()
    if n == alvoLower or (d ~= "" and d == alvoLower) then
      return true, { UserId = reg.UserId, Nome = reg.Nome, DisplayName = reg.DisplayName, Online = Players:GetPlayerByUserId(reg.UserId) ~= nil }
    end
    if not parcial and (n:find(alvoLower, 1, true) or (d ~= "" and d:find(alvoLower, 1, true))) then
      parcial = { UserId = reg.UserId, Nome = reg.Nome, DisplayName = reg.DisplayName, Online = Players:GetPlayerByUserId(reg.UserId) ~= nil }
    end
  end

  local ok, uid = pcall(Players.GetUserIdFromNameAsync, Players, limpo)
  if ok and type(uid) == "number" and uid > 0 then
    local nomeReal, disp = resolverNomePorId(uid)
    return true, { UserId = uid, Nome = nomeReal, DisplayName = disp, Online = Players:GetPlayerByUserId(uid) ~= nil }
  end

  if parcial then
    return true, parcial
  end
  return false, "Jogador '" .. limpo .. "' nao encontrado."
end

function Servico:EstadoServidor(admin)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local lista = {}
  local totalMinerios, totalMaquinas = 0, 0
  local terrenos = workspace:FindFirstChild("Terrenos")
  if terrenos then
    for _, t in terrenos:GetChildren() do
      local donoId = t:GetAttribute("DonoUserId")
      if type(donoId) == "number" and donoId > 0 then
        local dono = Players:GetPlayerByUserId(donoId)
        local pMaq = t:FindFirstChild("Maquinas")
        local pMin = t:FindFirstChild("Minerios")
        local qMaq = if pMaq then #pMaq:GetChildren() else 0
        local qMin = if pMin then #pMin:GetChildren() else 0
        totalMaquinas += qMaq
        totalMinerios += qMin
        local expLv = dono and (dono:GetAttribute("Upgrade_Expansao") or 0) or 0
        local lado = Upgrades.TamanhosPlot[expLv + 1] or 12
        table.insert(lista, {
          Terreno = t.Name,
          UserId = donoId,
          Nome = if dono then dono.Name else ("UserId " .. donoId),
          Maquinas = qMaq,
          Minerios = qMin,
          Lado = lado,
          Reencarnacoes = dono and (dono:GetAttribute("Reencarnacoes") or 0) or 0,
          Ascensoes = dono and (dono:GetAttribute("Ascensoes") or 0) or 0,
        })
      end
    end
  end
  table.sort(lista, function(a, b) return a.Minerios > b.Minerios end)
  local temBackup = {}
  for uid in backupsReset do temBackup[tostring(uid)] = true end
  return true, {
    Terrenos = lista,
    TotalMinerios = totalMinerios,
    TotalMaquinas = totalMaquinas,
    TemBackup = temBackup,
  }
end

function Servico:TeleportarPlot(admin, alvoUserId)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local terreno = acharTerreno(alvoUserId)
  local piso = terreno and terreno:FindFirstChild("Piso")
  if not piso or not piso:IsA("BasePart") then return false, "Terreno do jogador nao encontrado." end
  local char = admin.Character
  local root = char and char:FindFirstChild("HumanoidRootPart")
  if not root then return false, "Seu personagem nao esta pronto." end
  root.CFrame = piso.CFrame * CFrame.new(0, piso.Size.Y * 0.5 + 5, piso.Size.Z * 0.5 + 6)
  return true, "Teleportado para o terreno de UserId " .. alvoUserId .. "."
end

function Servico:TrazerJogador(admin, alvoUserId)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local alvo = Players:GetPlayerByUserId(alvoUserId)
  if not alvo then return false, "Jogador nao esta online." end
  local rAdmin = admin.Character and admin.Character:FindFirstChild("HumanoidRootPart")
  local rAlvo = alvo.Character and alvo.Character:FindFirstChild("HumanoidRootPart")
  if not rAdmin or not rAlvo then return false, "Personagem indisponivel." end
  rAlvo.CFrame = rAdmin.CFrame * CFrame.new(0, 2, -5)
  return true, alvo.Name .. " trazido ate voce."
end

function Servico:Expulsar(admin, alvoUserId, motivo)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  if alvoUserId == admin.UserId then return false, "Voce nao pode expulsar a si mesmo." end
  local alvo = Players:GetPlayerByUserId(alvoUserId)
  if not alvo then return false, "Jogador nao esta online." end
  local msg = if type(motivo) == "string" and motivo:match("%S") then motivo else "Removido por um administrador."
  alvo:Kick(msg)
  return true, alvo.Name .. " expulso do servidor."
end

function Servico:EnviarAviso(admin, alvoUserId, texto)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  if type(texto) ~= "string" or not texto:match("%S") then return false, "Digite a mensagem do aviso." end
  local limpo = texto:sub(1, 240)
  if alvoUserId == 0 then
    avisoRemote:FireAllClients(limpo, admin.Name)
    return true, "Aviso enviado para todos os jogadores."
  end
  local alvo = Players:GetPlayerByUserId(alvoUserId)
  if not alvo then return false, "Jogador nao esta online." end
  avisoRemote:FireClient(alvo, limpo, admin.Name)
  return true, "Aviso enviado para " .. alvo.Name .. "."
end

function Servico:LimparMinerios(admin, alvoUserId)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local removidos = 0
  if alvoUserId == 0 then
    local terrenos = workspace:FindFirstChild("Terrenos")
    if terrenos then
      for _, t in terrenos:GetChildren() do
        removidos += limparFisicoTerreno(t, false)
      end
    end
    return true, "Removidos " .. removidos .. " minerio(s) do servidor."
  end
  local terreno = acharTerreno(alvoUserId)
  if not terreno then return false, "Terreno nao encontrado." end
  removidos = limparFisicoTerreno(terreno, false)
  return true, "Removidos " .. removidos .. " minerio(s) da plot."
end

function Servico:LimparPlot(admin, alvoUserId, modo)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local alvo, dados, err = obterAlvoOnline(alvoUserId)
  if not dados then return false, err end
  local d = dados._perfil.Data
  local recolhidas = 0
  if modo == "Recolher" then
    recolhidas = devolverPlotParaEstoque(dados, alvoUserId, false)
  elseif modo == "Apagar" then
    recolhidas = #(d.MaquinasColocadas or {})
    d.MaquinasColocadas = {}
    limparFisicoTerreno(acharTerreno(alvoUserId), true)
  else
    return false, "Modo invalido."
  end
  Historico.Evento(d, "ADM_Plot", { Autor = admin.UserId, Modo = modo, Pecas = recolhidas })
  dados:Sincronizar()
  return true, (if modo == "Recolher" then "Recolhidas " else "Apagadas ") .. recolhidas .. " peca(s) de " .. alvo.Name .. "."
end

function Servico:DesvincularCoop(admin, alvoUserId)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local alvo, dados, err = obterAlvoOnline(alvoUserId)
  if not dados then return false, err end
  alvo:SetAttribute("CoopDonoUserId", 0)
  alvo:SetAttribute("PermissoesCoop", nil)
  dados:Sincronizar()
  return true, "Sessao Coop de " .. alvo.Name .. " redefinida."
end

function Servico:EditarRapido(admin, alvoUserId, campo, valor, chave)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local alvo, dados, err = obterAlvoOnline(alvoUserId)
  if not dados then return false, err end
  local d = dados._perfil.Data

  if campo == "Dinheiro" then
    local txt = tostring(valor or ""):gsub("%s+", "")
    local res
    if txt == "0" or txt == "$0" then
      res = "0"
    else
      local interpretado, erroInt = InterpretarInteiro(txt)
      if not interpretado then return false, erroInt or "Valor de dinheiro invalido." end
      res = interpretado
    end
    dados:_DefinirSaldo(res)
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "Dinheiro", Valor = res })
    dados:Sincronizar()
    return true, "Dinheiro de " .. alvo.Name .. " atualizado."

  elseif campo == "Reencarnacoes" then
    local n = tonumber(valor)
    if not n or n < 0 or n % 1 ~= 0 or n >= 2 ^ 53 then return false, "Numero de renascimentos invalido." end
    d.Reencarnacoes = n
    if (d.Vidas or 1) < n + 1 then d.Vidas = n + 1 end
    entregarRecompensasAteCiclo(d, n)
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "Reencarnacoes", Valor = n })
    dados:Sincronizar()
    return true, "Renascimentos de " .. alvo.Name .. " definidos para " .. n .. "."

  elseif campo == "Vidas" then
    local n = tonumber(valor)
    if not n or n < 1 or n % 1 ~= 0 or n >= 2 ^ 53 then return false, "Numero de vidas invalido." end
    d.Vidas = n
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "Vidas", Valor = n })
    dados:Sincronizar()
    return true, "Vidas de " .. alvo.Name .. " definidas para " .. n .. "."

  elseif campo == "Ascensoes" then
    local n = tonumber(valor)
    if not n or n < 0 or n % 1 ~= 0 or n >= 10000 then return false, "Numero de ascensoes invalido." end
    d.Ascensoes = n
    if (d.Transicoes or 0) < n then d.Transicoes = n end
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "Ascensoes", Valor = n })
    dados:Sincronizar()
    return true, "Ascensoes de " .. alvo.Name .. " definidas para " .. n .. "."

  elseif campo == "Transicoes" then
    local n = tonumber(valor)
    if not n or n < 0 or n % 1 ~= 0 or n >= 2 ^ 53 then return false, "Numero de transicoes invalido." end
    d.Transicoes = n
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "Transicoes", Valor = n })
    dados:Sincronizar()
    return true, "Transicoes de " .. alvo.Name .. " definidas para " .. n .. "."

  elseif campo == "Tutorial" then
    if valor ~= "Concluido" and valor ~= "Convite" and valor ~= "Ativo" then
      return false, "Modo de tutorial invalido."
    end
    d.Tutorial = { Modo = valor, Etapa = if valor == "Concluido" then 7 else 0 }
    dados:Sincronizar()
    return true, "Tutorial de " .. alvo.Name .. " definido para " .. valor .. "."

  elseif campo == "Upgrade" then
    local item = Upgrades.Item(chave)
    local n = tonumber(valor)
    if not item or not Upgrades.Valido(n, chave) then return false, "Upgrade ou nivel invalido." end
    if chave == "Expansao" then
      d.ExpansaoPlot = n
      aplicarExpansaoTerreno(alvoUserId, n)
    else
      d.Upgrades = d.Upgrades or {}
      d.Upgrades[chave] = n
      if chave == "Motores" then d.VelocidadeMotores = n end
    end
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "Upgrade_" .. chave, Valor = n })
    dados:Sincronizar()
    return true, item.Nome .. " definido para nivel " .. n .. "."

  elseif campo == "TodosUpgrades" then
    local nivelAlvo = if valor == "Max" then 5 else 0
    d.Upgrades = d.Upgrades or {}
    for _, item in Upgrades.Itens do
      local nv = if nivelAlvo == 0 then 0 else #item.Precos
      if item.Id == "Expansao" then
        d.ExpansaoPlot = nv
        aplicarExpansaoTerreno(alvoUserId, nv)
      else
        d.Upgrades[item.Id] = nv
      end
    end
    d.VelocidadeMotores = nivelAlvo
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "TodosUpgrades", Valor = valor })
    dados:Sincronizar()
    return true, (if nivelAlvo > 0 then "Todos os 10 upgrades maximizados" else "Todos os 10 upgrades zerados") .. " para " .. alvo.Name .. "."

  elseif campo == "Inventario" then
    local item = Catalogo[chave]
    local n = tonumber(valor)
    if not item or not n or n < 0 or n % 1 ~= 0 or n >= 2 ^ 53 then return false, "Peca ou quantidade invalida." end
    d.Inventory = d.Inventory or {}
    d.Inventory[chave] = n
    if item.Renascimento then
      local naPlot = 0
      for _, reg in d.MaquinasColocadas or {} do
        if reg.MaquinaId == chave then naPlot += 1 end
      end
      d.RecompensasReencarnacao = d.RecompensasReencarnacao or {}
      d.RecompensasReencarnacao[chave] = { Quantidade = n + naPlot }
    end
    Historico.Evento(d, "ADM_Editar", { Autor = admin.UserId, Campo = "Inventario_" .. chave, Valor = n })
    dados:Sincronizar()
    return true, item.Nome .. " -> " .. n .. " unidade(s) no inventario."
  end

  return false, "Campo desconhecido."
end

function Servico:EntregarKit(admin, alvoUserId, categoria, quantidade)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local alvo, dados, err = obterAlvoOnline(alvoUserId)
  if not dados then return false, err end
  local qtd = math.clamp(math.floor(tonumber(quantidade) or 1), 1, 999)
  local d = dados._perfil.Data
  d.Inventory = d.Inventory or {}
  d.RecompensasReencarnacao = d.RecompensasReencarnacao or {}
  local alteradas = 0

  for id, item in Catalogo do
    local ehTransp = true
    for _, c in item.Componentes or {} do
      if c.Tipo == "Soltador" or c.Tipo == "Modificador" or c.Tipo == "Vendedor" then ehTransp = false; break end
    end
    local inclui = false
    if categoria == "Tudo" then
      inclui = true
    elseif categoria == "Loja" then
      inclui = not item.Obtencao and not item.Renascimento and not item.Receita and not ehTransp
    elseif categoria == "Renascimento" then
      inclui = item.Renascimento == true
    elseif categoria == "Craft" then
      inclui = item.Receita ~= nil
    elseif categoria == "Transporte" then
      inclui = ehTransp
    end

    if inclui then
      local novoTotal = math.min(2 ^ 53 - 1, (d.Inventory[id] or 0) + qtd)
      d.Inventory[id] = novoTotal
      if item.Renascimento then
        local naPlot = 0
        for _, reg in d.MaquinasColocadas or {} do
          if reg.MaquinaId == id then naPlot += 1 end
        end
        d.RecompensasReencarnacao[id] = { Quantidade = novoTotal + naPlot }
      end
      alteradas += 1
    end
  end

  Historico.Evento(d, "ADM_Kit", { Autor = admin.UserId, Categoria = categoria, Quantidade = qtd, Tipos = alteradas })
  dados:Sincronizar()
  return true, string.format("Entregue +%dx em %d tipo(s) (%s) para %s.", qtd, alteradas, categoria, alvo.Name)
end

function Servico:AplicarPreset(admin, alvoUserId, presetId)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local alvo, dados, err = obterAlvoOnline(alvoUserId)
  if not dados then return false, err end
  local d = dados._perfil.Data
  backupsReset[alvoUserId] = copiarProfundo(d)

  local function setUpgrades(nivel, expLv)
    d.Upgrades = d.Upgrades or {}
    for _, item in Upgrades.Itens do
      if item.Id == "Expansao" then
        d.ExpansaoPlot = expLv
        aplicarExpansaoTerreno(alvoUserId, expLv)
      else
        d.Upgrades[item.Id] = math.min(nivel, #item.Precos)
      end
    end
    d.VelocidadeMotores = math.min(nivel, 5)
  end

  if presetId == "Inicio" then
    d.Reencarnacoes, d.Vidas, d.Ascensoes, d.Transicoes = 0, 1, 0, 0
    d.Tutorial = { Modo = "Concluido", Etapa = 7 }
    setUpgrades(0, 0)
    dados:_DefinirSaldo("1000")
  elseif presetId == "MidGame" then
    d.Reencarnacoes, d.Vidas, d.Ascensoes, d.Transicoes = 15, 25, 0, 0
    d.Tutorial = { Modo = "Concluido", Etapa = 7 }
    setUpgrades(2, 2)
    entregarRecompensasAteCiclo(d, 15)
    dados:_DefinirSaldo("1" .. string.rep("0", 70))
  elseif presetId == "PreAscensao" then
    d.Reencarnacoes, d.Vidas, d.Ascensoes, d.Transicoes = 50, 150, 0, 0
    d.Tutorial = { Modo = "Concluido", Etapa = 7 }
    setUpgrades(5, 5)
    entregarRecompensasAteCiclo(d, 50)
    d.Inventory = d.Inventory or {}
    for id, item in Catalogo do
      if item.Receita then d.Inventory[id] = math.max(d.Inventory[id] or 0, 1) end
    end
    dados:_DefinirSaldo("1" .. string.rep("0", 308))
  elseif presetId == "PosAscensao" then
    d.Reencarnacoes, d.Vidas, d.Ascensoes, d.Transicoes = 0, 1, 1, 5
    d.Tutorial = { Modo = "Concluido", Etapa = 7 }
    setUpgrades(5, 5)
    dados:_DefinirSaldo("1" .. string.rep("0", 320))
  else
    return false, "Preset desconhecido."
  end

  Historico.Evento(d, "ADM_Preset", { Autor = admin.UserId, Preset = presetId })
  dados:Sincronizar()
  return true, "Preset '" .. presetId .. "' aplicado em " .. alvo.Name .. " (backup salvo)."
end

function Servico:ResetarProgresso(admin, alvoUserId, escopo, motivo)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local alvo, dados, err = obterAlvoOnline(alvoUserId)
  if not dados then return false, err end
  local d = dados._perfil.Data
  backupsReset[alvoUserId] = copiarProfundo(d)
  local motivoLimpo = if type(motivo) == "string" and motivo:match("%S") then motivo:sub(1, 120) else "Reset ADM"

  if escopo == "Ciclo" then
    local novo = reinicioCiclo:Preparar(d)
    novo.Upgrades = novo.Upgrades or {}
    for _, item in Upgrades.Itens do
      if item.Permanente and item.Id ~= "Expansao" then
        novo.Upgrades[item.Id] = Upgrades.Nivel(d, item.Id)
      end
    end
    devolverPlotParaEstoque(dados, alvoUserId, true)
    for id, item in Catalogo do
      if item.Obtencao then
        novo.Inventory[id] = d.Inventory[id] or 0
        if d.InventarioPersonalizado and d.InventarioPersonalizado[id] then
          novo.InventarioPersonalizado[id] = copiarProfundo(d.InventarioPersonalizado[id])
        end
      end
    end
    novo.Dinheiro = "0"
    Historico.Evento(novo, "ADM_Reset", { Autor = admin.UserId, Escopo = "Ciclo", Motivo = motivoLimpo })
    dados._perfil.Data = novo
    dados:Sincronizar()
    return true, "Ciclo atual de " .. alvo.Name .. " resetado (permanentes preservados; backup salvo)."

  elseif escopo == "Upgrades" then
    d.Upgrades = d.Upgrades or {}
    for _, item in Upgrades.Itens do
      if item.Id == "Expansao" then
        d.ExpansaoPlot = 0
        devolverPlotParaEstoque(dados, alvoUserId, false)
        aplicarExpansaoTerreno(alvoUserId, 0)
      else
        d.Upgrades[item.Id] = 0
      end
    end
    d.VelocidadeMotores = 0
    Historico.Evento(d, "ADM_Reset", { Autor = admin.UserId, Escopo = "Upgrades", Motivo = motivoLimpo })
    dados:Sincronizar()
    return true, "Todos os upgrades de " .. alvo.Name .. " foram zerados e a plot voltou para 12x12x12 (backup salvo)."

  elseif escopo == "Inventario" then
    d.MaquinasColocadas = {}
    limparFisicoTerreno(acharTerreno(alvoUserId), true)
    d.Inventory = {}
    for id in Catalogo do d.Inventory[id] = 0 end
    d.Inventory.MineradoraBasica = 1
    d.Inventory.Esteira2x2 = 10
    d.Inventory.FornalhaBasica = 1
    d.InventarioPersonalizado = {}
    d.RecompensasReencarnacao = {}
    Historico.Evento(d, "ADM_Reset", { Autor = admin.UserId, Escopo = "Inventario", Motivo = motivoLimpo })
    dados:Sincronizar()
    return true, "Inventario e plot de " .. alvo.Name .. " resetados para o kit inicial (backup salvo)."

  elseif escopo == "Renascimentos" then
    d.Reencarnacoes = 0
    d.Vidas = 1
    d.RecompensasReencarnacao = {}
    for id, item in Catalogo do
      if item.Renascimento then
        d.Inventory[id] = 0
        if d.InventarioPersonalizado then d.InventarioPersonalizado[id] = nil end
      end
    end
    for i = #(d.MaquinasColocadas or {}), 1, -1 do
      local reg = d.MaquinasColocadas[i]
      if reg and Catalogo[reg.MaquinaId] and Catalogo[reg.MaquinaId].Renascimento then
        table.remove(d.MaquinasColocadas, i)
      end
    end
    local terreno = acharTerreno(alvoUserId)
    local pasta = terreno and terreno:FindFirstChild("Maquinas")
    if pasta then
      for _, m in pasta:GetChildren() do
        if Catalogo[m.Name] and Catalogo[m.Name].Renascimento then m:Destroy() end
      end
    end
    Historico.Evento(d, "ADM_Reset", { Autor = admin.UserId, Escopo = "Renascimentos", Motivo = motivoLimpo })
    dados:Sincronizar()
    return true, "Renascimentos e recompensas de " .. alvo.Name .. " resetados (backup salvo)."

  elseif escopo == "Ascensoes" then
    d.Ascensoes = 0
    d.Transicoes = 0
    d.RecompensasAscensao = {}
    for id, item in Catalogo do
      if item.Obtencao == "Ascensão" then d.Inventory[id] = 0 end
    end
    Historico.Evento(d, "ADM_Reset", { Autor = admin.UserId, Escopo = "Ascensoes", Motivo = motivoLimpo })
    dados:Sincronizar()
    return true, "Ascensoes e transicoes de " .. alvo.Name .. " resetadas (backup salvo)."

  elseif escopo == "Total" then
    local novo = reinicioTotal:Preparar(d)
    novo.GeracaoProgresso = (d.GeracaoProgresso or 0) + 1
    novo.NomeJogador = alvo.Name
    limparFisicoTerreno(acharTerreno(alvoUserId), true)
    aplicarExpansaoTerreno(alvoUserId, 0)
    alvo:SetAttribute("CoopDonoUserId", 0)
    alvo:SetAttribute("PermissoesCoop", nil)
    Historico.Evento(novo, "ADM_Reset", { Autor = admin.UserId, Escopo = "Total", Motivo = motivoLimpo })
    dados._perfil.Data = novo
    dados:Sincronizar()
    return true, "Progresso TOTAL de " .. alvo.Name .. " resetado para o inicio! Backup de recuperacao salvo nesta sessao."
  end

  return false, "Escopo de reset invalido."
end

function Servico:RestaurarBackup(admin, alvoUserId)
  if not ehAdmin(admin) then return false, "Sem permissao." end
  local salvo = backupsReset[alvoUserId]
  if not salvo then return false, "Nenhum backup de sessao disponivel para este jogador." end
  local alvo, dados, err = obterAlvoOnline(alvoUserId)
  if not dados then return false, err end
  local restaurado = copiarProfundo(salvo)
  restaurado.GeracaoProgresso = (dados._perfil.Data.GeracaoProgresso or 0) + 1
  dados._perfil.Data = restaurado
  limparFisicoTerreno(acharTerreno(alvoUserId), true)
  aplicarExpansaoTerreno(alvoUserId, restaurado.ExpansaoPlot or 0)
  dados:Sincronizar()
  return true, "Backup restaurado para " .. alvo.Name .. " (se havia pecas na plot, reconecte para recarrega-las)."
end

Networker.server.new("AdministracaoExtra", Servico, {
  Servico.ObterHistoricoJogadores,
  Servico.ResolverJogador,
  Servico.EstadoServidor,
  Servico.TeleportarPlot,
  Servico.TrazerJogador,
  Servico.Expulsar,
  Servico.EnviarAviso,
  Servico.LimparMinerios,
  Servico.LimparPlot,
  Servico.DesvincularCoop,
  Servico.EditarRapido,
  Servico.EntregarKit,
  Servico.AplicarPreset,
  Servico.ResetarProgresso,
  Servico.RestaurarBackup,
})