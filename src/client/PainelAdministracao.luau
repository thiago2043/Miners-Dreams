local Players = game:GetService("Players")
local R = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Http = game:GetService("HttpService")
local Networker = require(R.Packages.Networker)
local MonitorRecursos = require(R.Shared.MonitorRecursos)
local Catalogo = require(R.Shared.CatalogoMaquinas)
local Upgrades = require(R.Shared.Upgrades)
local InterpretarInteiro = require(R.Shared.InterpretarInteiro)
local Abreviar = require(script.Parent.FormatarNumero).Inteiro
local bloco = require(R.Shared.Medidas).Bloco
local Janela = require(script.Parent.PainelProgressao)
local Botao = require(script.Parent.Botao)
local AnimacaoInterface = require(script.Parent.AnimacaoInterface)

local Painel = {}
Painel.__index = Painel

local camposEdicao = {
  { Id = "Dinheiro", Nome = "Dinheiro" },
  { Id = "Reencarnacoes", Nome = "Renascim." },
  { Id = "Vidas", Nome = "Vidas" },
  { Id = "Ascensoes", Nome = "Ascensoes" },
  { Id = "Transicoes", Nome = "Transicoes" },
  { Id = "Upgrade", Nome = "Upgrade" },
  { Id = "Inventario", Nome = "Inventario" },
  { Id = "Tutorial", Nome = "Tutorial" },
}
local tiposPlot = { "Adicionar", "Reposicionar", "Recolher", "Remover" }
local nomesPlot = {
  Adicionar = "Adicionar peca",
  Reposicionar = "Reposicionar",
  Recolher = "Recolher peca",
  Remover = "Remover peca",
}

local function dataFmt(t)
  return t and t > 0 and os.date("!%d/%m/%Y %H:%M:%S", t) .. " UTC" or "sem amostra"
end

local function dataCurta(t)
  return t and t > 0 and os.date("%d/%m %H:%M", t) or "antigo"
end

local function dinheiro(v)
  return "$" .. Abreviar(v or "0")
end

local function tripla(texto)
  local valores = {}
  for v in texto:gmatch("[^,%s]+") do table.insert(valores, tonumber(v) or false) end
  return valores
end

local function criarBannerAviso(jogador)
  local pg = jogador:WaitForChild("PlayerGui")
  local gui = Instance.new("ScreenGui")
  gui.Name = "AvisoAdministracaoHUD"
  gui.ResetOnSpawn = false
  gui.DisplayOrder = 120
  gui.Parent = pg

  local caixa = Instance.new("Frame")
  caixa.Name = "Banner"
  caixa.AnchorPoint = Vector2.new(0.5, 0)
  caixa.Position = UDim2.new(0.5, 0, 0, 18)
  caixa.Size = UDim2.new(0, 460, 0, 72)
  caixa.BackgroundColor3 = Color3.fromRGB(24, 34, 48)
  caixa.BorderSizePixel = 0
  caixa.Visible = false
  caixa.Parent = gui
  local canto = Instance.new("UICorner")
  canto.CornerRadius, canto.Parent = UDim.new(0, 10), caixa
  local borda = Instance.new("UIStroke")
  borda.Color, borda.Thickness, borda.Parent = Color3.fromRGB(112, 198, 255), 1.5, caixa

  local lbl = Instance.new("TextLabel")
  lbl.Position, lbl.Size = UDim2.fromOffset(14, 8), UDim2.new(1, -28, 1, -16)
  lbl.BackgroundTransparency, lbl.TextWrapped = 1, true
  lbl.Font, lbl.TextSize, lbl.TextColor3 = Enum.Font.SourceSansBold, 16, Color3.fromRGB(240, 246, 255)
  lbl.Parent = caixa
  return gui, caixa, lbl
end

function Painel.new(pai, jogador, nav, rede, confirmacao, abrirCatalogo)
  local janela = Janela.new(pai, nav, "Administracao", "Administracao", nil, nil, 640, jogador)
  local redeExtra = Networker.client.new("AdministracaoExtra", {})
  local guiAviso, caixaAviso, lblAviso = criarBannerAviso(jogador)

  local self = setmetatable({
    _janela = janela,
    _grupo = janela._grupo,
    _jogador = jogador,
    _nav = nav,
    _rede = rede,
    _redeExtra = redeExtra,
    _confirmacao = confirmacao,
    _abrirCatalogo = abrirCatalogo,
    _botoes = {},
    _conexoesExtra = {},
    _aba = "Jogadores",
    _subLog = "Recursos",
    _tipo = "Dinheiro",
    _pagina = 1,
    _online = {},
    _perfis = {},
    _historicoJogadores = {},
    _filtroJogadores = "",
    _estadoServidor = nil,
    _tempo = 10,
    _guiAviso = guiAviso,
    _tokenAviso = 0,
  }, Painel)

  task.spawn(function()
    local ev = R:WaitForChild("AvisoAdministracao", 15)
    if ev and ev:IsA("RemoteEvent") and not self._destruido then
      table.insert(self._conexoesExtra, ev.OnClientEvent:Connect(function(msg, autor)
        if self._destruido then return end
        self._tokenAviso += 1
        local tk = self._tokenAviso
        lblAviso.Text = "[AVISO ADM - " .. tostring(autor or "Sistema") .. "]\n" .. tostring(msg or "")
        caixaAviso.Visible = true
        task.delay(6.5, function()
          if not self._destruido and self._tokenAviso == tk then caixaAviso.Visible = false end
        end)
      end))
    end
  end)

  self._conexao = Run.Heartbeat:Connect(function(dt)
    if not self._grupo.Visible or not jogador:GetAttribute("Administrador") then return end
    if self._aba == "Logs & Recursos" and self._subLog == "Recursos" and self._autoRecursos ~= false then
      self._tempoRecursos = (self._tempoRecursos or 0) - dt
      if self._tempoRecursos <= 0 then
        self._tempoRecursos = 2.0
        self:CarregarEstadoServidor()
        self:CarregarRecursos()
      end
      return
    end
    self._tempo += dt
    if self._tempo >= 10 then
      self._tempo = 0
      task.spawn(function()
        self:Listar(true)
        self:CarregarEstadoServidor()
      end)
    end
  end)

  self:_Desenhar()
  return self
end

function Painel:Atualizar()
  self._janela:Atualizar()
  if not self._jogador:GetAttribute("Administrador") then self._grupo.Visible = false end
  if self._grupo.Visible and not self._carregou then
    self._carregou = true
    self._tempo = 0
    task.spawn(function()
      self:Listar(false)
      self:CarregarEstadoServidor()
    end)
  end
end

function Painel:_Texto(nome, texto, y, altura, tamanho)
  return self._janela:Texto(self._janela.Conteudo, nome, texto, UDim2.fromOffset(0, y), UDim2.new(1, -8, 0, altura), tamanho or 15)
end

function Painel:_Botao(nome, texto, y, callback, x, largura, cor, alt)
  local b = Botao.new(self._janela.Conteudo, nome, callback)
  local o = b:ObterInstancia()
  o.Text, o.Position, o.Size = texto, UDim2.new(x or 0, 0, 0, y), UDim2.new(largura or 1, -6, 0, alt or 38)
  o.BackgroundColor3 = cor or Color3.fromRGB(34, 42, 52)
  o.TextColor3, o.Font, o.TextSize = Color3.new(1, 1, 1), Enum.Font.SourceSansBold, 14
  o.TextWrapped, o.BorderSizePixel = true, 0
  local canto = Instance.new("UICorner")
  canto.CornerRadius, canto.Parent = UDim.new(0, 6), o
  b:DefinirDisponivel(true)
  table.insert(self._botoes, b)
  return b
end

function Painel:_Entrada(nome, texto, dica, y)
  self:_Texto(nome .. "Rotulo", dica, y, 20, 14)
  local b = Instance.new("TextBox")
  b.Name, b.Text, b.PlaceholderText = nome, texto or "", dica
  b.ClearTextOnFocus, b.TextXAlignment = false, Enum.TextXAlignment.Left
  b.Position, b.Size = UDim2.fromOffset(0, y + 22), UDim2.new(1, -8, 0, 38)
  b.BackgroundColor3, b.TextColor3, b.TextSize, b.Font = Color3.fromRGB(30, 32, 40), Color3.new(1, 1, 1), 15, Enum.Font.SourceSans
  b.BorderSizePixel, b.Parent = 0, self._janela.Conteudo
  local padding = Instance.new("UIPadding")
  padding.PaddingLeft, padding.Parent = UDim.new(0, 8), b
  return b
end

function Painel:_Rede(metodo, ...)
  local r = table.pack(pcall(self._rede.fetch, self._rede, metodo, ...))
  if self._destruido then return end
  if not r[1] then self._mensagem = "Falha de comunicacao com o servidor."; return end
  return table.unpack(r, 2, r.n)
end

function Painel:_Extra(metodo, ...)
  if self._ocupado or self._destruido then return false, "Aguarde a acao atual." end
  self._ocupado = true
  local ok, sucesso, msg = pcall(self._redeExtra.fetch, self._redeExtra, metodo, ...)
  self._ocupado = false
  if self._destruido then return false, nil end
  if not ok then
    self._mensagem = "Falha ao chamar AdministracaoExtra."
    self:_Desenhar()
    return false, self._mensagem
  end
  self._mensagem = if type(msg) == "string" then msg else (if sucesso then "Acao aplicada." else "Acao recusada.")
  if self._dados and self._dados.Online then
    task.spawn(function()
      self:CarregarEstadoServidor()
      self:Consultar(self._dados.UserId, true)
    end)
  else
    self:_Desenhar()
  end
  return sucesso == true, self._mensagem
end

function Painel:CarregarEstadoServidor()
  if self._destruido then return end
  local ok, sucesso, est = pcall(self._redeExtra.fetch, self._redeExtra, "EstadoServidor")
  if self._destruido then return end
  if ok and sucesso and type(est) == "table" then
    self._estadoServidor = est
  end
end

function Painel:CarregarHistoricoJogadores()
  if self._destruido then return end
  local ok, sucesso, lista = pcall(self._redeExtra.fetch, self._redeExtra, "ObterHistoricoJogadores", self._perfis)
  if self._destruido then return end
  if ok and sucesso and type(lista) == "table" then
    self._historicoJogadores = lista
    if self._aba == "Jogadores" and self._grupo.Visible then
      self:_Desenhar()
    end
  end
end

function Painel:Listar(apenasOnline, cursor)
  if self._ocupado or self._destruido then return end
  self._ocupado = true
  local resposta, erro = self:_Rede("Listar", cursor, apenasOnline)
  self._ocupado = false
  if self._destruido then return end
  if resposta then
    self._online = resposta.Online or {}
    if not apenasOnline then self._perfis, self._proxima = resposta.Perfis or {}, resposta.Proxima end
    if self._dados then
      self._dados.Online = self._online[tostring(self._dados.UserId)] ~= nil
      if self._dados.Online then self._dados.Resumo = self._online[tostring(self._dados.UserId)] end
    end
    task.spawn(function() self:CarregarHistoricoJogadores() end)
  else
    self._mensagem = erro or self._mensagem
  end
  if self._aba == "Jogadores" then self:_Desenhar() end
end

function Painel:Consultar(entrada, preservarMensagem, abrirReset)
  if self._ocupado or self._destruido then return end
  local alvoId = entrada
  if type(entrada) == "string" then
    local limpo = entrada:gsub("^%s+", ""):gsub("%s+$", "")
    if limpo == "" then
      self._mensagem = "Digite o nome do jogador ou UserId."
      self:_Desenhar()
      return
    end
    if limpo:match("^%d+$") then
      alvoId = tonumber(limpo)
    else
      self._ocupado = true
      local ok, achou, info = pcall(self._redeExtra.fetch, self._redeExtra, "ResolverJogador", limpo)
      self._ocupado = false
      if self._destruido then return end
      if not ok or not achou or type(info) ~= "table" or not info.UserId then
        self._mensagem = if ok and type(info) == "string" then info else ("Jogador '" .. limpo .. "' nao encontrado.")
        self:_Desenhar()
        return
      end
      alvoId = info.UserId
    end
  end

  self._ocupado = true
  local dados, erro = self:_Rede("Consultar", alvoId)
  self._ocupado = false
  if self._destruido then return end
  if dados then
    self._dados = dados
    self._pagina = 1
    self._peca = nil
    if not preservarMensagem then self._mensagem = nil end
    if abrirReset then
      self._aba = "Progresso"
      self._resetConfirmando = "Total"
    elseif self._aba == "Jogadores" then
      self._aba = "Progresso"
      self._resetConfirmando = nil
    end
  else
    self._mensagem = erro or self._mensagem
  end
  self:_Desenhar()
end

function Painel:_SeletorTempoReal(y)
  local escopo = self._escolhendo
  local campo = self:_Entrada("Filtro", self._filtro or "", "Digite para filtrar em tempo real (max. 40 exibidos)", y)
  self:_Botao("VoltarEditor", "Voltar", y + 66, function() self._escolhendo = nil; self:_Desenhar() end, 0, 1, Color3.fromRGB(58, 46, 54))
  y += 112

  local entradas = {}
  if escopo == "Plot" then
    for _, r in self._dados.Plot or {} do
      table.insert(entradas, { Id = r.Id, Nome = (Catalogo[r.MaquinaId] or {}).Nome or r.MaquinaId, Registro = r })
    end
  elseif escopo == "Upgrade" then
    for _, u in Upgrades.Itens do table.insert(entradas, { Id = u.Id, Nome = u.Nome }) end
  else
    for id, c in Catalogo do table.insert(entradas, { Id = id, Nome = c.Nome }) end
  end
  table.sort(entradas, function(a, b) return a.Nome < b.Nome end)

  local termo = (self._filtro or ""):lower()
  local exibidos = 0
  for _, e in entradas do
    if termo ~= "" and not e.Nome:lower():find(termo, 1, true) and not tostring(e.Id):lower():find(termo, 1, true) then
      continue
    end
    exibidos += 1
    if exibidos > 40 then
      self:_Texto("MaisItens", "... refine a busca para ver outros itens.", y, 24, 14)
      y += 28
      break
    end
    local texto = e.Nome
    if e.Registro then
      local p = e.Registro.Posicao
      texto ..= string.format(" • (%g, %g, %g) bl", p[1] / bloco, p[2] / bloco, p[3] / bloco)
    end
    self:_Botao("Escolha_" .. tostring(e.Id), texto, y, function()
      if escopo == "Plot" then self._peca = e.Registro else self._chave = e.Id end
      self._escolhendo = nil
      self:_Desenhar()
    end, 0, 1, nil, 36)
    y += 40
  end

  campo:GetPropertyChangedSignal("Text"):Connect(function()
    if self._destruido or self._escolhendo ~= escopo then return end
    self._filtro = campo.Text
    task.defer(function()
      if not self._destruido and self._escolhendo == escopo then
        local posCursor = campo.CursorPosition
        self:_Desenhar()
        local novo = self._janela.Conteudo:FindFirstChild("Filtro")
        if novo and novo:IsA("TextBox") then
          novo:CaptureFocus()
          novo.CursorPosition = posCursor
        end
      end
    end)
  end)

  return y
end

function Painel:_PedirReset(d, escopo, titulo, avisoExtra)
  if not d.Online and escopo ~= "Total" then
    self._mensagem = "Resets parciais exigem o jogador online. Para offline use Zerar Total."
    self:_Desenhar()
    return
  end
  self._confirmacao:Pedir("Administracao", 1, function()
    self:_Extra("ResetarProgresso", d.UserId, escopo, "Reset ADM (" .. escopo .. ")")
  end, titulo .. " de " .. d.Nome .. "?\n\n" .. avisoExtra .. "\nUm backup de sessao sera salvo automaticamente.")
end

function Painel:_DesenharProgresso(y)
  local d, r = self._dados, self._dados.Resumo
  local pAlvo = Players:GetPlayerByUserId(d.UserId)
  local asc = pAlvo and (pAlvo:GetAttribute("Ascensoes") or 0) or (r.Ascensoes or 0)
  local trans = pAlvo and (pAlvo:GetAttribute("Transicoes") or 0) or (r.Transicoes or 0)
  local coopId = pAlvo and (pAlvo:GetAttribute("CoopDonoUserId") or 0) or 0
  local ladoPlot = Upgrades.TamanhosPlot[(r.Expansao or 0) + 1] or 12

  local resumo = string.format(
    "%s • %s/s\n%s vidas • %s renascimentos • %s ascensoes (%s transicoes)\nPlot %d³ (%s pecas) • %s no inventario • Coop: %s",
    dinheiro(r.Dinheiro), dinheiro(r.GanhosPorSegundo),
    tostring(r.Vidas or 1), tostring(r.Reencarnacoes or 0), tostring(asc), tostring(trans),
    ladoPlot, tostring(r.Plot or 0), Abreviar(r.Inventario or 0),
    if coopId ~= 0 then ("UserId " .. coopId) else "Solo"
  )
  self:_Texto("Resumo", resumo, y, 76, 15)
  y += 80

  -- Central de Reset de Progresso (em destaque quando aberta via atalho Reset)
  self:_Texto("SecReset", "Central de Reset de Progresso (" .. d.Nome .. ")", y, 22, 16)
  y += 26
  local resets = {
    { "Ciclo", "Resetar Ciclo", "Dinheiro, upgrades de ciclo e pecas da loja voltam ao inicio. Renascimentos e permanentes ficam." },
    { "Inventario", "Resetar Inv./Plot", "Limpa plot e inventario e restaura apenas o kit inicial." },
    { "Renascimentos", "Resetar Renasc.", "Zera renascimentos, vidas e recompensas de renascimento." },
    { "Ascensoes", "Resetar Ascensoes", "Zera ascensoes, transicoes e premios de ascensao." },
  }
  for i, rs in resets do
    self:_Botao("Reset_" .. rs[1], rs[2], y + math.floor((i - 1) / 2) * 40, function()
      self:_PedirReset(d, rs[1], rs[2], rs[3])
    end, ((i - 1) % 2) * 0.5, 0.5, Color3.fromRGB(96, 44, 48), 34)
  end
  y += 84

  self:_Botao("ResetTotal", "ZERAR PROGRESSO TOTAL DE " .. string.upper(tostring(d.Nome)) .. "...", y, function()
    self._resetConfirmando = if self._resetConfirmando == "Total" then nil else "Total"
    self:_Desenhar()
  end, 0, 1, Color3.fromRGB(132, 34, 42), 40)
  y += 46

  if self._resetConfirmando == "Total" then
    self:_Texto("AvisoZerar", "Atencao: dinheiro, vidas, renascimentos, ascensoes, upgrades, plot, inventario, blueprints e recordes voltam ao inicio.", y, 42, 14)
    y += 46
    local boxNome = self:_Entrada("ConfirmarResetNome", "", "Digite o nome '" .. d.Nome .. "' para confirmar o Reset Total", y)
    y += 66
    local boxMot = self:_Entrada("MotivoResetTotal", "Reset total ADM", "Motivo do reset", y)
    y += 66
    self:_Botao("ConfirmarResetTotal", "CONFIRMAR RESET TOTAL", y, function()
      local digitado = (boxNome.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if digitado:lower() ~= tostring(d.Nome):lower() and digitado ~= tostring(d.UserId) then
        self._mensagem = "Digite o nome '" .. d.Nome .. "' para confirmar o reset."
        self:_Desenhar()
        return
      end
      self._resetConfirmando = nil
      local motivoTxt = if boxMot.Text:match("%S") then boxMot.Text else "Reset total ADM"
      if d.Online then
        self:_Extra("ResetarProgresso", d.UserId, "Total", motivoTxt)
      else
        local pedido = {
          Tipo = "Zerar",
          Confirmacao = tostring(d.UserId),
          Motivo = motivoTxt,
          Geracao = d.Resumo.Geracao or 0,
        }
        self._ocupado = true
        local _, msg = self:_Rede("Alterar", d.UserId, pedido)
        self._ocupado = false
        self._mensagem = msg or "Solicitacao de reset offline enviada."
        self:Consultar(d.UserId, true)
      end
    end, 0, 0.65, Color3.fromRGB(156, 36, 44), 38)
    self:_Botao("CancelarResetTotal", "Cancelar", y, function()
      self._resetConfirmando = nil
      self:_Desenhar()
    end, 0.65, 0.35, Color3.fromRGB(52, 56, 66), 38)
    y += 46
  end

  local temBkp = self._estadoServidor and self._estadoServidor.TemBackup and self._estadoServidor.TemBackup[tostring(d.UserId)]
  if temBkp and d.Online then
    self:_Botao("RestaurarBkp", "Restaurar ultimo backup desta sessao", y, function()
      self._confirmacao:Pedir("Administracao", 1, function()
        self:_Extra("RestaurarBackup", d.UserId)
      end, "Restaurar o backup salvo antes do ultimo reset/preset de " .. d.Nome .. "?")
    end, 0, 1, Color3.fromRGB(42, 92, 118), 36)
    y += 42
  end

  -- Presets rapidos de teste
  self:_Texto("SecPresets", "Presets de teste & upgrades em lote", y + 4, 22, 16)
  y += 30
  local presets = {
    { "Inicio", "Inicio (R=0)", Color3.fromRGB(45, 62, 82) },
    { "MidGame", "Mid (R=15 / 20³)", Color3.fromRGB(45, 76, 92) },
    { "PreAscensao", "Pre-Asc (R=50 / 32³)", Color3.fromRGB(44, 92, 74) },
    { "PosAscensao", "Pos-Asc (Asc=1)", Color3.fromRGB(82, 54, 108) },
  }
  for i, p in presets do
    self:_Botao("Preset_" .. p[1], p[2], y + math.floor((i - 1) / 2) * 42, function()
      self._confirmacao:Pedir("Administracao", 1, function()
        self:_Extra("AplicarPreset", d.UserId, p[1])
      end, "Aplicar preset '" .. p[2] .. "' em " .. d.Nome .. "?\nUm backup de sessao sera salvo antes.")
    end, ((i - 1) % 2) * 0.5, 0.5, p[3], 36)
  end
  y += 88

  self:_Botao("MaxUpgrades", "Maximizar 10 Upgrades", y, function()
    self:_Extra("EditarRapido", d.UserId, "TodosUpgrades", "Max")
  end, 0, 0.5, Color3.fromRGB(36, 86, 68), 36)
  self:_Botao("ZeroUpgrades", "Zerar 10 Upgrades", y, function()
    self:_PedirReset(d, "Upgrades", "Zerar todos os upgrades", "Todos os 10 upgrades voltam ao nivel 0 e a plot volta para 12x12x12.")
  end, 0.5, 0.5, Color3.fromRGB(92, 54, 44), 36)
  y += 44

  -- Kits de pecas em lote
  self:_Texto("SecKits", "Entregar kits de pecas (+1x no inventario)", y, 22, 16)
  y += 26
  local kits = {
    { "Loja", "+1x Loja", 1 },
    { "Renascimento", "+1x Renasc.", 1 },
    { "Craft", "+1x Craft", 1 },
    { "Transporte", "+10x Transp.", 10 },
    { "Tudo", "+1x Tudo (423)", 1 },
  }
  for i, k in kits do
    local col = (i - 1) % 3
    local lin = math.floor((i - 1) / 3)
    self:_Botao("Kit_" .. k[1], k[2], y + lin * 40, function()
      self:_Extra("EntregarKit", d.UserId, k[1], k[3])
    end, col / 3, 1 / 3, Color3.fromRGB(40, 58, 78), 34)
  end
  y += 86

  self:_Texto("SecUpgLista", "Upgrades atuais (10)", y, 22, 15)
  y += 24
  local linhasU = {}
  for _, u in Upgrades.Itens do
    local n = (u.Id == "Expansao" and r.Expansao or (r.Upgrades and r.Upgrades[u.Id])) or 0
    table.insert(linhasU, u.Nome .. ": " .. n .. "/" .. #u.Precos)
  end
  self:_Texto("ResumoUpgrades", table.concat(linhasU, "  •  "), y, 92, 13)
  y += 96
  return y
end

function Painel:_DesenharEditar(y)
  if self._escolhendo then return self:_SeletorTempoReal(y) end
  local d = self._dados

  for i, c in camposEdicao do
    local col = (i - 1) % 4
    local lin = math.floor((i - 1) / 4)
    local cor = if self._tipo == c.Id then Color3.fromRGB(48, 98, 128) else Color3.fromRGB(34, 42, 52)
    self:_Botao("Campo_" .. c.Id, c.Nome, y + lin * 38, function()
      self._tipo = c.Id
      self._escolhendo = nil
      self:_Desenhar()
    end, col * 0.25, 0.25, cor, 34)
  end
  y += 82

  local tipo = self._tipo
  if tipo == "Tutorial" then
    self:_Texto("TutInfo", "Defina o estado do tutorial do jogador (somente online):", y, 24, 14)
    y += 28
    for i, modo in { "Concluido", "Ativo", "Convite" } do
      self:_Botao("Tut_" .. modo, modo, y, function()
        self:_Extra("EditarRapido", d.UserId, "Tutorial", modo)
      end, (i - 1) / 3, 1 / 3, Color3.fromRGB(42, 68, 86), 36)
    end
    return y + 46
  end

  if tipo == "Upgrade" or tipo == "Inventario" then
    if tipo == "Upgrade" and not Upgrades.Item(self._chave) then self._chave = "Extracao" end
    if tipo == "Inventario" and not Catalogo[self._chave] then self._chave = "Esteira2x2" end
    local nomeChave = if tipo == "Upgrade" then Upgrades.Item(self._chave).Nome else Catalogo[self._chave].Nome
    self:_Botao("ChaveSel", nomeChave .. " • trocar (busca rapida)", y, function()
      self._escolhendo = if tipo == "Upgrade" then "Upgrade" else "Catalogo"
      self._filtro = ""
      self:_Desenhar()
    end, 0, 1, Color3.fromRGB(42, 58, 76), 38)
    y += 44
  end

  local pAlvo = Players:GetPlayerByUserId(d.UserId)
  local esperado
  if tipo == "Dinheiro" then esperado = d.Resumo.Dinheiro
  elseif tipo == "Vidas" then esperado = d.Resumo.Vidas or 1
  elseif tipo == "Reencarnacoes" then esperado = d.Resumo.Reencarnacoes or 0
  elseif tipo == "Ascensoes" then esperado = pAlvo and (pAlvo:GetAttribute("Ascensoes") or 0) or (d.Resumo.Ascensoes or 0)
  elseif tipo == "Transicoes" then esperado = pAlvo and (pAlvo:GetAttribute("Transicoes") or 0) or (d.Resumo.Transicoes or 0)
  elseif tipo == "Inventario" then esperado = (d.Inventario and d.Inventario[self._chave]) or 0
  elseif tipo == "Upgrade" then esperado = (self._chave == "Expansao" and d.Resumo.Expansao or (d.Resumo.Upgrades and d.Resumo.Upgrades[self._chave])) or 0
  end

  local dicaVal = if tipo == "Dinheiro" then "Novo dinheiro (aceita 50Qd, 1e308, 10TiDTgTc ou digitos)" else "Novo valor inteiro"
  local campoVal = self:_Entrada("Valor", tostring(esperado or "0"), dicaVal, y)
  y += 66

  if tipo == "Dinheiro" then
    local atalhos = { "1e12", "1e21", "1e60", "1e150", "1e308", "1e1000" }
    for i, at in atalhos do
      self:_Botao("DinAt_" .. at, "$" .. at, y + math.floor((i - 1) / 3) * 36, function()
        campoVal.Text = at
        if d.Online then self:_Extra("EditarRapido", d.UserId, "Dinheiro", at) end
      end, ((i - 1) % 3) / 3, 1 / 3, Color3.fromRGB(38, 74, 62), 32)
    end
    y += 76
  elseif tipo == "Reencarnacoes" then
    for i, n in { 0, 1, 5, 15, 30, 50 } do
      self:_Botao("RenAt_" .. n, "R=" .. n, y, function()
        campoVal.Text = tostring(n)
        if d.Online then self:_Extra("EditarRapido", d.UserId, "Reencarnacoes", n) end
      end, (i - 1) / 6, 1 / 6, Color3.fromRGB(48, 56, 86), 32)
    end
    y += 38
  end

  local campoMot = self:_Entrada("Motivo", "Acao ADM", "Motivo (opcional para si mesmo)", y)
  y += 66

  self:_Botao("AplicarEdicao", "Aplicar alteracao", y, function()
    local valTxt = campoVal.Text
    if tipo == "Dinheiro" and valTxt ~= "0" then
      local parsed, errInt = InterpretarInteiro(valTxt)
      if not parsed then self._mensagem = errInt or "Formato de dinheiro invalido."; self:_Desenhar(); return end
      valTxt = parsed
    end
    if d.Online then
      local valEnviar = if tipo == "Dinheiro" then valTxt else tonumber(valTxt)
      self:_Extra("EditarRapido", d.UserId, tipo, valEnviar, self._chave)
      return
    end
    local pedido = {
      Tipo = tipo,
      Chave = self._chave,
      Esperado = esperado,
      Valor = if tipo == "Dinheiro" then valTxt else tonumber(valTxt),
      Motivo = if campoMot.Text:match("%S") then campoMot.Text else "Acao ADM",
      Geracao = d.Resumo.Geracao or 0,
    }
    self._ocupado = true
    local _, msg = self:_Rede("Alterar", d.UserId, pedido)
    self._ocupado = false
    self._mensagem = msg or "Alteracao offline processada."
    self:Consultar(d.UserId, true)
  end, 0, 1, Color3.fromRGB(42, 102, 82), 40)
  return y + 48
end

function Painel:_DesenharPlot(y)
  if self._escolhendo then return self:_SeletorTempoReal(y) end
  local d = self._dados

  self:_Texto("SecPlotAcoes", "Acoes rapidas na plot de " .. d.Nome, y, 22, 16)
  y += 26
  self:_Botao("TpPlot", "Teleportar para plot", y, function() self:_Extra("TeleportarPlot", d.UserId) end, 0, 0.5, Color3.fromRGB(42, 72, 98), 36)
  self:_Botao("TrazerJog", "Trazer jogador", y, function() self:_Extra("TrazerJogador", d.UserId) end, 0.5, 0.5, Color3.fromRGB(42, 72, 98), 36)
  y += 40
  self:_Botao("RecolherPlot", "Recolher plot inteira", y, function()
    self._confirmacao:Pedir("Administracao", 1, function()
      self:_Extra("LimparPlot", d.UserId, "Recolher")
    end, "Recolher todas as pecas da plot de " .. d.Nome .. " para o inventario?")
  end, 0, 0.5, Color3.fromRGB(82, 68, 38), 36)
  self:_Botao("ApagarPlot", "Apagar plot inteira", y, function()
    self._confirmacao:Pedir("Administracao", 1, function()
      self:_Extra("LimparPlot", d.UserId, "Apagar")
    end, "APAGAR todas as pecas colocadas na plot de " .. d.Nome .. " sem devolver?")
  end, 0.5, 0.5, Color3.fromRGB(116, 40, 46), 36)
  y += 40
  self:_Botao("LimparMinPlot", "Limpar minerios da plot", y, function() self:_Extra("LimparMinerios", d.UserId) end, 0, 0.5, Color3.fromRGB(46, 66, 78), 36)
  self:_Botao("DesvincCoop", "Desvincular Coop", y, function() self:_Extra("DesvincularCoop", d.UserId) end, 0.5, 0.5, Color3.fromRGB(64, 52, 76), 36)
  y += 48

  self:_Texto("SecPlotInd", "Edicao individual por coordenadas", y, 22, 15)
  y += 26
  if not table.find(tiposPlot, self._tipo) then self._tipo = "Adicionar" end
  for i, tp in tiposPlot do
    local cor = if self._tipo == tp then Color3.fromRGB(48, 93, 120) else Color3.fromRGB(34, 42, 52)
    self:_Botao("Plot_" .. tp, nomesPlot[tp], y + math.floor((i - 1) / 2) * 38, function()
      self._tipo = tp; self._escolhendo = nil; self:_Desenhar()
    end, ((i - 1) % 2) * 0.5, 0.5, cor, 34)
  end
  y += 82

  local tipo = self._tipo
  if tipo == "Adicionar" then
    if not Catalogo[self._chave] then self._chave = "Esteira2x2" end
    self:_Botao("PlotChave", Catalogo[self._chave].Nome .. " • escolher", y, function()
      self._escolhendo = "Catalogo"; self._filtro = ""; self:_Desenhar()
    end)
    y += 44
  else
    local nomeP = self._peca and ((Catalogo[self._peca.MaquinaId] or {}).Nome or self._peca.MaquinaId) .. " • trocar" or "Escolher peca da plot"
    self:_Botao("PlotPeca", nomeP, y, function()
      self._escolhendo = "Plot"; self._filtro = ""; self:_Desenhar()
    end)
    y += 44
  end

  local posBox, giroBox
  if tipo == "Adicionar" or tipo == "Reposicionar" then
    local p = self._peca and self._peca.Posicao
    posBox = self:_Entrada("Posicao", p and string.format("%g, %g, %g", p[1] / bloco, p[2] / bloco, p[3] / bloco) or "0, 0, 0", "Posicao X, Y, Z em blocos", y)
    y += 66
    giroBox = self:_Entrada("Giro", "0, 0, 0", "Rotacao X, Y, Z em graus", y)
    y += 66
  end
  local motBox = self:_Entrada("MotivoPlot", "Ajuste de plot ADM", "Motivo", y)
  y += 66

  self:_Botao("AplicarPlot", "Executar acao na peca", y, function()
    local pedido = {
      Tipo = tipo,
      Chave = self._chave,
      MaquinaId = if tipo == "Adicionar" then self._chave else nil,
      PecaId = self._peca and self._peca.Id or nil,
      PosicaoAnterior = self._peca and self._peca.Posicao or nil,
      Posicao = posBox and tripla(posBox.Text) or nil,
      Giro = giroBox and tripla(giroBox.Text) or nil,
      Motivo = if motBox.Text:match("%S") then motBox.Text else "Ajuste ADM",
      Geracao = d.Resumo.Geracao or 0,
    }
    self._ocupado = true
    local _, msg = self:_Rede("Alterar", d.UserId, pedido)
    self._ocupado = false
    self._mensagem = msg or "Operacao concluida."
    self:Consultar(d.UserId, true)
  end, 0, 1, Color3.fromRGB(42, 102, 82), 38)
  return y + 46
end

function Painel:_DesenharLogsERecursos(y)
  for i, sub in { "Recursos", "Historico", "Registro" } do
    local cor = if self._subLog == sub then Color3.fromRGB(48, 93, 120) else Color3.fromRGB(34, 42, 52)
    self:_Botao("SubLog_" .. sub, sub, y, function()
      self._subLog = sub
      self._pagina = 1
      if sub == "Recursos" then
        self:CarregarEstadoServidor()
        self:CarregarRecursos()
      end
      self:_Desenhar()
    end, (i - 1) / 3, 1 / 3, cor, 34)
  end
  y += 40

  if self._subLog == "Recursos" then
    local est = self._estadoServidor
    if est then
      self:_Texto("SrvResumo", string.format("Terrenos ativos: %d • Maquinas 3D: %d • Minerios ativos: %d", #est.Terrenos, est.TotalMaquinas, est.TotalMinerios), y, 26, 15)
      y += 28
      self:_Botao("LimparMinSrv", "Limpar TODOS os minerios do servidor (" .. est.TotalMinerios .. ")", y, function()
        self:_Extra("LimparMinerios", 0)
      end, 0, 1, Color3.fromRGB(108, 52, 46), 34)
      y += 40
      for _, t in est.Terrenos do
        self:_Botao("Ter_" .. t.UserId, string.format("%s (%s, %d³) • %d maq • %d minerios • R=%d Asc=%d", t.Nome, t.Terreno, t.Lado, t.Maquinas, t.Minerios, t.Reencarnacoes, t.Ascensoes), y, function()
          self:Consultar(t.UserId)
        end, 0, 1, Color3.fromRGB(30, 38, 48), 32)
        y += 36
      end
    end
    y = self:_DesenharRecursos(y)
    return y
  end

  if not self._dados then
    self:_Texto("SemAlvoLog", "Selecione um jogador para visualizar Historico ou Registro.", y, 40, 15)
    return y + 44
  end

  local historico = self._subLog == "Historico"
  local d = self._dados
  if historico then
    self:_Botao("ToggleMarcos", self._marcos and "Exibindo: Marcos • trocar p/ Medidas" or "Exibindo: Medidas • trocar p/ Marcos", y, function()
      self._marcos = not self._marcos; self._pagina = 1; self:_Desenhar()
    end, 0, 1, nil, 34)
    y += 40
  end

  local lista = if historico then (self._marcos and d.Historico.Eventos or d.Historico.Amostras) else d.Historico.Alteracoes
  lista = lista or {}
  local paginas = math.max(1, math.ceil(#lista / 20))
  self._pagina = math.clamp(self._pagina, 1, paginas)
  self:_Botao("PagAnt", "◂ " .. self._pagina .. "/" .. paginas, y, function() self._pagina = math.max(1, self._pagina - 1); self:_Desenhar() end, 0, 0.5, nil, 32)
  self:_Botao("PagProx", "Proxima ▸", y, function() self._pagina = math.min(paginas, self._pagina + 1); self:_Desenhar() end, 0.5, 0.5, nil, 32)
  y += 38

  if #lista == 0 then
    self:_Texto("LogVazio", "Nenhum registro encontrado.", y, 32, 15)
    return y + 36
  end
  for i = #lista - (self._pagina - 1) * 20, math.max(1, #lista - self._pagina * 20 + 1), -1 do
    local a = lista[i]
    local txt = dataFmt(a.Instante) .. "\n"
    if historico and not self._marcos then
      txt ..= dinheiro(a.Dinheiro) .. " • " .. dinheiro(a.GanhosPorSegundo) .. "/s • " .. tostring(a.Vidas) .. " vidas • " .. tostring(a.Plot) .. " pecas"
    elseif historico then
      txt ..= tostring(a.Tipo) .. " • " .. Http:JSONEncode(a.Detalhes or {})
    else
      txt ..= (a.Sucesso and "Aplicada" or "Recusada") .. " [" .. tostring(a.Id or ""):sub(1, 8) .. "] • " .. tostring(a.Tipo) .. " • autor " .. tostring(a.Autor) .. "\n" .. tostring(a.Motivo or "") .. " — " .. tostring(a.Mensagem or "")
    end
    local alt = math.clamp(math.ceil(#txt / 52) * 18 + 20, 48, 120)
    self:_Texto("Log_" .. i, txt, y, alt, 14)
    y += alt + 6
  end
  return y
end

function Painel:_Desenhar()
  if self._destruido then return end
  for _, b in self._botoes do b:Destruir() end
  table.clear(self._botoes)
  for _, c in self._janela.Conteudo:GetChildren() do c:Destroy() end

  local busca = self:_Entrada("Jogador", "", "Buscar jogador pelo nome ou UserId (pressione Enter)", 0)
  busca.FocusLost:Connect(function(enterPressed)
    if enterPressed and busca.Text:match("%S") then
      self:Consultar(busca.Text)
    end
  end)

  self:_Botao("Buscar", "Buscar", 64, function() self:Consultar(busca.Text) end, 0, 0.34, nil, 36)
  self:_Botao("MeuPerfil", "Meu perfil", 64, function() self:Consultar(self._jogador.UserId) end, 0.34, 0.33, Color3.fromRGB(40, 82, 108), 36)
  self:_Botao("Atualizar", "Atualizar", 64, function()
    self:CarregarEstadoServidor()
    if self._aba == "Logs & Recursos" and self._subLog == "Recursos" then self:CarregarRecursos()
    elseif self._dados and self._aba ~= "Jogadores" then self:Consultar(self._dados.UserId, true)
    else self:Listar(false) end
  end, 0.67, 0.33, nil, 36)

  local y = 106
  if self._abrirCatalogo then
    self:_Botao("CatalogoPecas", "Colocar pecas (Catalogo ADM - 423 modelos)", y, self._abrirCatalogo, 0, 1, Color3.fromRGB(44, 78, 96), 36)
    y += 42
  end

  local abas = { "Jogadores", "Progresso", "Editar", "Plot", "Logs & Recursos" }
  for i, nome in abas do
    local cor = if self._aba == nome then Color3.fromRGB(48, 93, 120) else Color3.fromRGB(34, 42, 52)
    self:_Botao("Aba_" .. nome, nome, y, function()
      self._aba = nome
      self._escolhendo = nil
      self._resetConfirmando = nil
      if nome == "Logs & Recursos" and self._subLog == "Recursos" then
        self:CarregarEstadoServidor()
        self:CarregarRecursos()
      elseif nome == "Jogadores" then
        task.spawn(function() self:CarregarHistoricoJogadores() end)
      end
      self:_Desenhar()
      AnimacaoInterface.TransicaoSubAba(self._janela.Conteudo)
    end, (i - 1) / #abas, 1 / #abas, cor, 36)
  end
  y += 42

  if self._mensagem and self._mensagem ~= "" then
    local lblMsg = self:_Texto("StatusADM", self._mensagem, y, 36, 14)
    lblMsg.TextColor3 = Color3.fromRGB(255, 218, 128)
    y += 40
  end

  if self._aba == "Jogadores" then
    local boxAviso = self:_Entrada("AvisoGlobal", "", "Aviso na tela (global ou para jogador online)", y)
    y += 64
    self:_Botao("EnviarGlobal", "Enviar aviso para TODOS no servidor", y, function()
      self:_Extra("EnviarAviso", 0, boxAviso.Text)
    end, 0, 1, Color3.fromRGB(44, 76, 102), 34)
    y += 42

    -- Filtro rapido do historico de jogadores
    local boxFiltroJog = self:_Entrada("FiltroHistoricoJog", self._filtroJogadores or "", "Filtrar jogadores online e historico por nome", y)
    y += 64
    boxFiltroJog:GetPropertyChangedSignal("Text"):Connect(function()
      if self._destruido or self._aba ~= "Jogadores" then return end
      self._filtroJogadores = boxFiltroJog.Text
      task.defer(function()
        if not self._destruido and self._aba == "Jogadores" then
          local pos = boxFiltroJog.CursorPosition
          self:_Desenhar()
          local nb = self._janela.Conteudo:FindFirstChild("FiltroHistoricoJog")
          if nb and nb:IsA("TextBox") then
            nb:CaptureFocus()
            nb.CursorPosition = pos
          end
        end
      end)
    end)

    local termo = (self._filtroJogadores or ""):lower()

    self:_Texto("OnlineTit", "Jogadores online", y, 22, 16)
    y += 26
    local linhas = {}
    for id, r in self._online do table.insert(linhas, { Id = tonumber(id) or id, Resumo = r }) end
    table.sort(linhas, function(a, b) return (a.Resumo.Nome or "") < (b.Resumo.Nome or "") end)
    local exibOnline = 0
    for _, e in linhas do
      local r = e.Resumo
      local uid = tonumber(e.Id) or 0
      local nomeJog = r.Nome or tostring(uid)
      if termo ~= "" and not nomeJog:lower():find(termo, 1, true) and not tostring(uid):find(termo, 1, true) then
        continue
      end
      exibOnline += 1
      self:_Botao("Pl_" .. uid, nomeJog .. " • R=" .. tostring(r.Reencarnacoes or 0) .. " • " .. dinheiro(r.Dinheiro), y, function()
        self:Consultar(uid)
      end, 0, 0.50, Color3.fromRGB(32, 40, 52), 36)
      self:_Botao("PlTp_" .. uid, "TP", y, function() self:_Extra("TeleportarPlot", uid) end, 0.50, 0.12, Color3.fromRGB(40, 68, 92), 36)
      self:_Botao("PlRs_" .. uid, "Reset", y, function() self:Consultar(uid, false, true) end, 0.62, 0.14, Color3.fromRGB(110, 44, 48), 36)
      self:_Botao("PlAv_" .. uid, "Aviso", y, function() self:_Extra("EnviarAviso", uid, boxAviso.Text) end, 0.76, 0.12, Color3.fromRGB(64, 62, 40), 36)
      self:_Botao("PlKk_" .. uid, "Kick", y, function()
        self._confirmacao:Pedir("Administracao", 1, function()
          self:_Extra("Expulsar", uid, boxAviso.Text)
        end, "Expulsar " .. nomeJog .. " do servidor?")
      end, 0.88, 0.12, Color3.fromRGB(128, 36, 42), 36)
      y += 40
    end
    if exibOnline == 0 then self:_Texto("SemOnline", "Nenhum jogador online corresponde ao filtro.", y, 26, 14); y += 30 end

    self:_Texto("HistJogTit", "Historico de jogadores que ja jogaram (" .. #self._historicoJogadores .. ")", y + 6, 22, 16)
    y += 32
    local exibHist = 0
    for _, reg in self._historicoJogadores do
      local nomeH = tostring(reg.Nome or ("UserId " .. reg.UserId))
      local dispH = if reg.DisplayName and reg.DisplayName ~= nomeH then (" (" .. reg.DisplayName .. ")") else ""
      if termo ~= "" and not nomeH:lower():find(termo, 1, true) and not (reg.DisplayName or ""):lower():find(termo, 1, true) and not tostring(reg.UserId):find(termo, 1, true) then
        continue
      end
      exibHist += 1
      if exibHist > 40 then
        self:_Texto("MaisHistJog", "... digite no filtro acima para localizar outros jogadores.", y, 24, 14)
        y += 28
        break
      end
      local statusTxt = if reg.Online then "ONLINE" else ("visto " .. dataCurta(reg.UltimoAcesso))
      self:_Botao("Hist_" .. reg.UserId, nomeH .. dispH .. " • " .. statusTxt, y, function()
        self:Consultar(reg.UserId)
      end, 0, 0.78, if reg.Online then Color3.fromRGB(32, 52, 46) else Color3.fromRGB(34, 38, 48), 34)
      self:_Botao("HistRs_" .. reg.UserId, "Reset", y, function()
        self:Consultar(reg.UserId, false, true)
      end, 0.78, 0.22, Color3.fromRGB(104, 42, 48), 34)
      y += 38
    end
    if exibHist == 0 then
      self:_Texto("SemHistJog", "Nenhum jogador no historico ainda. Novos jogadores sao salvos automaticamente ao entrar.", y, 36, 14)
      y += 40
    end
    if self._proxima then
      self:_Botao("MaisPerfis", "Carregar mais perfis antigos do DataStore", y, function() self:Listar(false, self._proxima) end, 0, 1, nil, 34)
      y += 38
    end

  elseif self._aba == "Logs & Recursos" then
    y = self:_DesenharLogsERecursos(y)

  elseif not self._dados then
    self:_Texto("SemAlvo", "Digite o nome de um jogador acima, clique em 'Meu perfil' ou escolha alguem na aba Jogadores.", y, 44, 15)
    y += 48

  else
    local d = self._dados
    self:_Texto("CabAlvo", d.Nome .. " • UserId " .. d.UserId .. " • " .. (d.Online and "ONLINE" or "OFFLINE"), y, 26, 16)
    y += 30
    if self._aba == "Progresso" then
      y = self:_DesenharProgresso(y)
    elseif self._aba == "Editar" then
      y = self:_DesenharEditar(y)
    elseif self._aba == "Plot" then
      y = self:_DesenharPlot(y)
    end
  end

  self._janela.Conteudo.CanvasSize = UDim2.fromOffset(0, y + 16)
end

function Painel:Destruir()
  self._destruido = true
  if self._conexao then self._conexao:Disconnect() end
  for _, c in self._conexoesExtra do c:Disconnect() end
  table.clear(self._conexoesExtra)
  for _, b in self._botoes do b:Destruir() end
  table.clear(self._botoes)
  if self._guiAviso then self._guiAviso:Destroy() end
  self._janela:Destruir()
end

function Painel:CarregarRecursos()
if self._destruido then return end
self._recursosCliente = MonitorRecursos.ColetarCliente(self._jogador)
if self._buscandoRecursos then return end
self._buscandoRecursos = true
task.spawn(function()
local ok, sucesso, dadosSrv = pcall(self._rede.fetch, self._rede, "Recursos")
self._buscandoRecursos = false
if self._destruido then return end
if ok and sucesso and type(dadosSrv) == "table" then
self._recursosServidor = dadosSrv
end
self._recursosCliente = MonitorRecursos.ColetarCliente(self._jogador)
if self._aba == "Recursos" and self._grupo.Visible then
local posRolagem = self._janela.Conteudo.CanvasPosition
self:_Desenhar()
self._janela.Conteudo.CanvasPosition = posRolagem
end
end)
end

function Painel:_CartaoMetricaBarra(nome, titulo, subtitulo, percentual, corBarra, y)
local quadro = Instance.new("Frame")
quadro.Name = nome
quadro.Position = UDim2.fromOffset(0, y)
quadro.Size = UDim2.new(1, -8, 0, 54)
quadro.BackgroundColor3 = Color3.fromRGB(28, 32, 40)
quadro.BorderSizePixel = 0
quadro.Parent = self._janela.Conteudo
local c = Instance.new("UICorner")
c.CornerRadius, c.Parent = UDim.new(0, 6), quadro

local tTitulo = self._janela:Texto(quadro, "Titulo", titulo, UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 20), 15, true)
tTitulo.TextTruncate = Enum.TextTruncate.AtEnd

local tSub = self._janela:Texto(quadro, "Subtitulo", subtitulo, UDim2.fromOffset(10, 22), UDim2.new(1, -20, 0, 16), 13)
tSub.TextColor3 = Color3.fromRGB(175, 190, 210)
tSub.TextTruncate = Enum.TextTruncate.AtEnd

local trilho = Instance.new("Frame")
trilho.Name = "Trilho"
trilho.Position = UDim2.fromOffset(10, 42)
trilho.Size = UDim2.new(1, -20, 0, 6)
trilho.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
trilho.BorderSizePixel = 0
trilho.Parent = quadro
local ct = Instance.new("UICorner")
ct.CornerRadius, ct.Parent = UDim.new(1, 0), trilho

local barra = Instance.new("Frame")
barra.Name = "Preenchimento"
barra.Size = UDim2.fromScale(math.clamp((percentual or 0) / 100, 0, 1), 1)
barra.BackgroundColor3 = corBarra or Color3.fromRGB(82, 214, 150)
barra.BorderSizePixel = 0
barra.Parent = trilho
local cb = Instance.new("UICorner")
cb.CornerRadius, cb.Parent = UDim.new(1, 0), barra

return y + 60
end

local function corPorSeveridade(percentual)
if percentual >= 65 then
return Color3.fromRGB(245, 95, 85)
elseif percentual >= 35 then
return Color3.fromRGB(245, 190, 75)
end
return Color3.fromRGB(80, 220, 145)
end

function Painel:_DesenharSecaoServidor(srv, y)
local tituloSrv = self:_Texto("TituloServidor", "━━ SERVIDOR (RECURSOS GLOBAIS) ━━", y, 28, 17)
tituloSrv.Font = Enum.Font.SourceSansBold
tituloSrv.TextColor3 = Color3.fromRGB(95, 205, 255)
y += 32

if not srv then
self:_Texto("CarregandoSrv", "Coletando métricas do servidor...", y, 32, 15)
return y + 38
end

local resumo1 = string.format(
"FPS Servidor: %.1f (%.2f ms/frame) • Scripts monitorados: %.2f ms/s\nMemória Total: %.1f MB • LuaHeap: %.1f MB\nRede: Envio %.1f KB/s • Receb. %.1f KB/s • Física %.1f KB/s\nMundo: %d minérios • %d máquinas • %d instâncias • %d contatos",
srv.FPS or 0, srv.FrameMs or 0, srv.ScriptsMsPorSegundo or 0,
srv.MemoriaTotalMb or 0, srv.MemoriaLuaMb or 0,
srv.RedeEnvioKbps or 0, srv.RedeRecebimentoKbps or 0, srv.FisicaEnvioKbps or 0,
srv.TotalMinerios or 0, srv.TotalMaquinas or 0, srv.Instancias or 0, srv.Contatos or 0
)
local lblRes = self:_Texto("ResumoServidor", resumo1, y, 88, 14)
lblRes.TextColor3 = Color3.fromRGB(220, 230, 245)
y += 94

local subCpu = self:_Texto("SubCpuSrv", "1. O que mais consome CPU no Servidor (Scripts):", y, 24, 16)
subCpu.Font = Enum.Font.SourceSansBold
subCpu.TextColor3 = Color3.fromRGB(135, 215, 255)
y += 28

if #(srv.Subsistemas or {}) == 0 then
self:_Texto("SemSubSrv", "Aguardando amostras de CPU...", y, 26, 14)
y += 30
else
for i, item in srv.Subsistemas do
local pct = item.PercentualScript or 0
local t1 = string.format("%dº  %s — %.2f ms/s (%g%%)", i, item.Nome, item.MsPorSegundo or 0, pct)
local t2 = string.format("%.3f ms/frame • %s", item.MsPorQuadro or 0, item.Detalhe ~= "" and item.Detalhe or "Ativo")
y = self:_CartaoMetricaBarra("SrvSub_" .. i, t1, t2, pct, corPorSeveridade(pct), y)
end
end

y += 6
local subPlot = self:_Texto("SubPlotSrv", "2. Plots que mais consomem recursos no Servidor:", y, 24, 16)
subPlot.Font = Enum.Font.SourceSansBold
subPlot.TextColor3 = Color3.fromRGB(135, 215, 255)
y += 28

if #(srv.Plots or {}) == 0 then
self:_Texto("SemPlotSrv", "Nenhuma plot ativa com peças ou minérios.", y, 26, 14)
y += 30
else
for i, p in srv.Plots do
local pct = p.Percentual or 0
local t1 = string.format("%dº  %s (%s) — %g%% da carga de plots", i, p.Nome, p.Dono, pct)
local t2 = string.format("%d minérios • %d máquinas • %d partes • %d efeitos", p.Minerios, p.Maquinas, p.Partes, p.Efeitos)
y = self:_CartaoMetricaBarra("SrvPlot_" .. i, t1, t2, pct, corPorSeveridade(pct), y)
end
end

if #(srv.TopMaquinas or {}) > 0 then
y += 6
local subMaq = self:_Texto("SubMaqSrv", "3. Máquinas em maior quantidade no Servidor:", y, 24, 16)
subMaq.Font = Enum.Font.SourceSansBold
subMaq.TextColor3 = Color3.fromRGB(135, 215, 255)
y += 28
local totalM = math.max(1, srv.TotalMaquinas or 1)
for i, m in srv.TopMaquinas do
local pct = math.clamp(math.round((m.Quantidade / totalM) * 1000) / 10, 0, 100)
local t1 = string.format("%dº  %s — ×%d unidades (%g%%)", i, m.Nome, m.Quantidade, pct)
local t2 = string.format("ID: %s • %d de %d máquinas colocadas", m.Id, m.Quantidade, totalM)
y = self:_CartaoMetricaBarra("SrvMaq_" .. i, t1, t2, pct, Color3.fromRGB(88, 178, 249), y)
end
end

y += 6
local subMem = self:_Texto("SubMemSrv", "4. O que mais consome Memória (RAM) no Servidor:", y, 24, 16)
subMem.Font = Enum.Font.SourceSansBold
subMem.TextColor3 = Color3.fromRGB(135, 215, 255)
y += 28

for i, tag in srv.MemoriaTags or {} do
local pct = tag.Percentual or 0
local t1 = string.format("%dº  %s — %.1f MB (%g%%)", i, tag.Nome, tag.Mb, pct)
local t2 = string.format("Consumo de memória interna do servidor (Total: %.1f MB)", srv.MemoriaTotalMb or 0)
y = self:_CartaoMetricaBarra("SrvMem_" .. i, t1, t2, pct, corPorSeveridade(pct), y)
end

return y + 10
end

function Painel:_DesenharSecaoCliente(cli, y)
local tituloCli = self:_Texto("TituloCliente", "━━ CLIENTE LOCAL (SEU DISPOSITIVO) ━━", y, 28, 17)
tituloCli.Font = Enum.Font.SourceSansBold
tituloCli.TextColor3 = Color3.fromRGB(95, 240, 175)
y += 32

if not cli then
cli = MonitorRecursos.ColetarCliente(self._jogador)
self._recursosCliente = cli
end

local resumoCli = string.format(
"FPS Cliente: %.1f (%.2f ms/frame) • Ping: %d ms\nRender CPU: %.2f ms • Render GPU: %.2f ms • Scripts UI/Visuais: %.2f ms/s\nMemória Total Cliente: %.1f MB • LuaHeap Cliente: %.1f MB\nRede Cliente: Receb. %.1f KB/s • Envio %.1f KB/s • Primitivas móveis: %d",
cli.FPS or 0, cli.FrameMs or 0, cli.PingMs or 0,
cli.CpuRenderMs or 0, cli.GpuRenderMs or 0, cli.ScriptsMsPorSegundo or 0,
cli.MemoriaTotalMb or 0, cli.MemoriaLuaMb or 0,
cli.RedeRecebimentoKbps or 0, cli.RedeEnvioKbps or 0, cli.PrimitivasMovimento or 0
)
local lblRes = self:_Texto("ResumoCliente", resumoCli, y, 88, 14)
lblRes.TextColor3 = Color3.fromRGB(220, 242, 232)
y += 94

local subCpu = self:_Texto("SubCpuCli", "1. O que mais consome CPU / Quadro no Cliente:", y, 24, 16)
subCpu.Font = Enum.Font.SourceSansBold
subCpu.TextColor3 = Color3.fromRGB(125, 245, 190)
y += 28

if #(cli.Subsistemas or {}) == 0 then
self:_Texto("SemSubCli", "Aguardando amostras do cliente...", y, 26, 14)
y += 30
else
for i, item in cli.Subsistemas do
local pct = item.PercentualScript or 0
local t1 = string.format("%dº  %s — %.2f ms/s (%g%%)", i, item.Nome, item.MsPorSegundo or 0, pct)
local t2 = string.format("%.3f ms/frame • %s", item.MsPorQuadro or 0, item.Detalhe ~= "" and item.Detalhe or "Ativo")
y = self:_CartaoMetricaBarra("CliSub_" .. i, t1, t2, pct, corPorSeveridade(pct), y)
end
end

y += 6
local subVis = self:_Texto("SubVisCli", "2. Elementos Gráficos / UI mais pesados no Cliente:", y, 24, 16)
subVis.Font = Enum.Font.SourceSansBold
subVis.TextColor3 = Color3.fromRGB(125, 245, 190)
y += 28

for i, ev in cli.ElementosVisuais or {} do
local pct = ev.Percentual or 0
local t1 = string.format("%dº  %s — %g%% do peso visual", i, ev.Nome, pct)
local t2 = ev.Detalhe
y = self:_CartaoMetricaBarra("CliVis_" .. i, t1, t2, pct, corPorSeveridade(pct), y)
end

y += 6
local subMem = self:_Texto("SubMemCli", "3. O que mais consome Memória (RAM/VRAM) no Cliente:", y, 24, 16)
subMem.Font = Enum.Font.SourceSansBold
subMem.TextColor3 = Color3.fromRGB(125, 245, 190)
y += 28

for i, tag in cli.MemoriaTags or {} do
local pct = tag.Percentual or 0
local t1 = string.format("%dº  %s — %.1f MB (%g%%)", i, tag.Nome, tag.Mb, pct)
local t2 = string.format("Memória alocada no cliente (Total: %.1f MB)", cli.MemoriaTotalMb or 0)
y = self:_CartaoMetricaBarra("CliMem_" .. i, t1, t2, pct, corPorSeveridade(pct), y)
end

return y + 10
end

function Painel:_DesenharRecursos(y)
self._visaoRecursos = self._visaoRecursos or "Ambos"
if self._autoRecursos == nil then self._autoRecursos = true end
if not self._recursosServidor and not self._buscandoRecursos then
self:CarregarRecursos()
end
self._recursosCliente = MonitorRecursos.ColetarCliente(self._jogador)

local opcoesVisao = {
{ "Ambos", "Ambos" },
{ "Servidor", "Só Servidor" },
{ "Cliente", "Só Cliente" },
}
for i, op in opcoesVisao do
local b = self:_Botao("VisaoRec_" .. op[1], op[2], y, function()
self._visaoRecursos = op[1]
self:_Desenhar()
end, (i - 1) * 0.25, 0.25)
if self._visaoRecursos == op[1] then
b:ObterInstancia().BackgroundColor3 = Color3.fromRGB(48, 93, 120)
end
end

local bAuto = self:_Botao("AutoRecursos", self._autoRecursos and "Auto: 1.5s" or "Pausado", y, function()
self._autoRecursos = not self._autoRecursos
if self._autoRecursos then self:CarregarRecursos() else self:_Desenhar() end
end, 0.75, 0.25)
bAuto:ObterInstancia().BackgroundColor3 = self._autoRecursos and Color3.fromRGB(40, 91, 76) or Color3.fromRGB(68, 45, 52)
y += 52

if self._visaoRecursos == "Ambos" or self._visaoRecursos == "Servidor" then
y = self:_DesenharSecaoServidor(self._recursosServidor, y)
end
if self._visaoRecursos == "Ambos" or self._visaoRecursos == "Cliente" then
y = self:_DesenharSecaoCliente(self._recursosCliente, y)
end
return y
end

return Painel