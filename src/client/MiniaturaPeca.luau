local MiniaturaPeca = {}
MiniaturaPeca.__index = MiniaturaPeca

local cacheEnquadramento = setmetatable({}, { __mode = "k" })

local function instanciaPesadaNaoVisual(obj)
return obj:IsA("LuaSourceContainer")
or obj:IsA("ParticleEmitter")
or obj:IsA("Beam")
or obj:IsA("Trail")
or obj:IsA("Fire")
or obj:IsA("Smoke")
or obj:IsA("Sparkles")
or obj:IsA("Light")
or obj:IsA("Sound")
or obj:IsA("SurfaceGui")
or obj:IsA("BillboardGui")
or obj:IsA("Highlight")
end

function MiniaturaPeca.new(pai, original, personalizacao)
local self = setmetatable({}, MiniaturaPeca)
self._viewport = Instance.new("ViewportFrame")
self._viewport.Name, self._viewport.BackgroundTransparency = "Miniatura", 1
self._viewport.Position, self._viewport.Size = UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6)
self._viewport.Ambient, self._viewport.LightColor = Color3.fromRGB(170, 170, 180), Color3.new(1, 1, 1)
self._viewport.LightDirection = Vector3.new(-1, -1, -1)
self._viewport.ZIndex, self._viewport.Parent = pai.ZIndex + 1, pai

local mundo = Instance.new("WorldModel")
mundo.Parent = self._viewport

local modelo = original:Clone()
for _, objeto in modelo:GetDescendants() do
if instanciaPesadaNaoVisual(objeto) then
objeto:Destroy()
elseif objeto:IsA("BasePart") then
objeto.Anchored, objeto.CanCollide, objeto.CanTouch, objeto.CanQuery = true, false, false, false
objeto.CastShadow = false
end
end
modelo.Parent = mundo

local temPersonalizacao = false
if personalizacao then
local dados = personalizacao.ObterDados and personalizacao:ObterDados()
temPersonalizacao = type(dados) == "table" and next(dados) ~= nil
if temPersonalizacao then
local sucesso, erro = pcall(function() personalizacao:Aplicar(modelo) end)
if not sucesso then self:Destruir(); error(erro) end
end
end

local cframeCamera = not temPersonalizacao and cacheEnquadramento[original] or nil
if not cframeCamera then
local caixa, tamanho = modelo:GetBoundingBox()
local distancia = math.max(tamanho.Magnitude / 2, 0.1) / math.sin(math.rad(35 / 2)) * 1.06
cframeCamera = CFrame.lookAt(caixa.Position + Vector3.new(1, 0.8, 1).Unit * distancia, caixa.Position)
if not temPersonalizacao then
cacheEnquadramento[original] = cframeCamera
end
end

local camera = Instance.new("Camera")
camera.FieldOfView = 35
camera.CFrame = cframeCamera
camera.Parent, self._viewport.CurrentCamera = self._viewport, camera
return self
end

function MiniaturaPeca:DefinirVisivel(visivel)
if self._destruido then return end
self._viewport.Visible = visivel == true
end

function MiniaturaPeca:Destruir()
if self._destruido then return end
self._destruido = true
self._viewport:Destroy()
end

return MiniaturaPeca