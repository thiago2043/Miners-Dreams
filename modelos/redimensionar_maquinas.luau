local r = require("@lune/roblox")
local grade = require("../src/shared/Medidas").Bloco
local V, CF = r.Vector3, r.CFrame
local M = {}

local function poseEmEscala(pose, ancora, escala)
	return CF.new(ancora + (pose.Position - ancora) * escala) * pose.Rotation
end

local function limites(parte, base)
	local pose = base:ToObjectSpace(parte.CFrame)
	local meioTamanho = parte.Size/2
	local x = pose.XVector * meioTamanho.X
	local y = pose.YVector * meioTamanho.Y
	local z = pose.ZVector * meioTamanho.Z
	local extensao = V.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
		math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
	return pose, extensao
end

local function sustentaBandeja(parte, base, meio, bandeja)
	if not parte:IsA("BasePart") then return false end
	local pose, extensao = limites(parte, base)
	return pose.Y + extensao.Y <= meio.Y + bandeja.Size.Y/2 + .01
		and math.abs(pose.X - meio.X) + extensao.X <= bandeja.Size.X/2 + .35
		and math.abs(pose.Z - meio.Z) + extensao.Z <= bandeja.Size.Z/2 + .35
end

local function ajustarReservaMineradora(caixa, itens)
	local minimo, maximo = V.one * math.huge, -V.one * math.huge
	local frente = caixa.Size.Z/2
	for _, parte in itens do
		if parte == caixa or not parte:IsA("BasePart") or parte:GetAttribute("MarcadorSaida")
			or (parte.Transparency == 1 and not parte.CanCollide) then continue end
		local pose, raio = limites(parte, caixa.CFrame)
		local a, b = pose.Position - raio, pose.Position + raio
		-- O trecho projetado da broca e do cabeçote não reserva o espaço da esteira.
		if a.Z >= frente then continue end
		minimo = minimo:Min(a)
		maximo = maximo:Max(V.new(b.X, b.Y, math.min(b.Z, frente)))
	end
	assert(minimo.X < maximo.X and minimo.Z < maximo.Z, caixa.Parent.Name)
	local function eixo(a, b, largura)
		local medida = math.clamp(math.ceil((b-a)/grade - .00001), 1, largura/grade)*grade
		local folga = (largura-medida)/2
		return medida, math.clamp((a+b)/2, -folga, folga)
	end
	local x, dx = eixo(minimo.X, maximo.X, caixa.Size.X)
	local z, dz = eixo(minimo.Z, maximo.Z, caixa.Size.Z)
	local deslocamento = V.new(dx, 0, dz)
	caixa.Size = V.new(x, caixa.Size.Y, z)
	caixa.CFrame *= CF.new(deslocamento)
	return deslocamento
end

function M.Aplicar(modelo, medidas)
	local caixa = assert(modelo:FindFirstChild("HitboxConstrucao"), modelo.Name)
	local anterior = V.new(table.unpack(medidas[1])) * grade
	local nova = V.new(table.unpack(medidas[2])) * grade
	if modelo:GetAttribute("EscalaUniforme") then
		assert(caixa.Size.Y == nova.Y and caixa.Size.X <= nova.X and caixa.Size.Z <= nova.Z, modelo.Name)
		return false
	end
	assert(not modelo:GetAttribute("DimensoesV5"), "Use o modelo original: " .. modelo.Name)
	assert(caixa.Size.X == anterior.X and caixa.Size.Z == anterior.Z and caixa.Size.Y >= anterior.Y, modelo.Name)

	local base = caixa.CFrame * CF.new(0, -caixa.Size.Y/2, 0)
	local saida = modelo:FindFirstChild("SaidaMinerio", true)
	local bandeja = modelo:FindFirstChild("BandejaEntrada")
	local sensor = modelo:FindFirstChild("SensorEntrada")
	assert(saida or (bandeja and sensor), modelo.Name)
	local porta = if saida then saida.Parent.CFrame * saida.CFrame else bandeja.CFrame
	local meio = base:PointToObjectSpace(porta.Position)
	local recuo = (anterior.Z - nova.Z) * (if saida then 1 else -1)
	local fimBandeja = if bandeja then meio.Z + bandeja.Size.Z/2 else anterior.Z/2
	local ancora = base:PointToWorldSpace(V.new(if saida then 0 else meio.X, 0, fimBandeja))

	local partesFixas = {[caixa] = true}
	local itens = modelo:GetDescendants()
	local escalaZ = nova.Z/anterior.Z
	local escalaX = nova.X/anterior.X
	if bandeja then
		partesFixas[bandeja], partesFixas[sensor], partesFixas[modelo.PrimaryPart] = true, true, true
		assert(math.abs(meio.X) + bandeja.Size.X/2 <= nova.X/2 + .001, modelo.Name)
		local fundo = anterior.Z/2
		assert(fundo - fimBandeja > 0 and fundo + recuo - fimBandeja > 0, modelo.Name)
		escalaZ = (fundo + recuo - fimBandeja) / (fundo - fimBandeja)
		local meiaLargura = math.abs(meio.X)
		escalaX = (nova.X/2 - meiaLargura) / (anterior.X/2 - meiaLargura)
		-- A base da bandeja ocupa a mesma célula e continua apoiando o piso da entrada.
		for _, p in itens do
			if sustentaBandeja(p, base, meio, bandeja) then partesFixas[p] = true end
		end
	end

	local escala = math.min(escalaX, escalaZ, nova.Y/caixa.Size.Y)
	assert(escala > 0 and escala <= 1, modelo.Name)
	for _, p in itens do
		if p:IsA("BasePart") and not partesFixas[p] then
			p.Size *= escala
			p.CFrame = poseEmEscala(p.CFrame, ancora, escala)
			p.PivotOffset = poseEmEscala(p.PivotOffset, V.zero, escala)
		elseif p:IsA("Attachment") and not partesFixas[p.Parent] then
			p.CFrame = poseEmEscala(p.CFrame, V.zero, escala)
		elseif p:IsA("SpecialMesh") and not partesFixas[p.Parent] then
			p.Offset *= escala
			if p.MeshType == r.Enum.MeshType.FileMesh then p.Scale *= escala end
		elseif p:IsA("Beam") then
			p.Width0 *= escala
			p.Width1 *= escala
			p.CurveSize0 *= escala
			p.CurveSize1 *= escala
		elseif p:IsA("Light") then
			p.Range *= escala
		end
	end

	caixa.Size = nova
	caixa.CFrame = base * CF.new(0, nova.Y/2, recuo/2)
	local deslocamento
	if saida then
		deslocamento = ajustarReservaMineradora(caixa, itens)
		local ponto = caixa.CFrame:PointToObjectSpace((saida.Parent.CFrame * saida.CFrame).Position)
		modelo:SetAttribute("AvancoSaidaBlocos", (ponto.Z-caixa.Size.Z/2)/grade)
		local frenteOriginal = V.zAxis * anterior.Z/2
		for _, nome in {"BaseBroca", "PontaBroca", "CentroIndicador"} do
			local p = modelo:GetAttribute(nome)
			if p then modelo:SetAttribute(nome, frenteOriginal + (p-frenteOriginal)*escala) end
		end
		for _, nome in {"RaioBroca", "LarguraCabecoteBlocos"} do
			local medida = modelo:GetAttribute(nome)
			if medida then modelo:SetAttribute(nome, medida*escala) end
		end
	end
	if modelo:GetAttribute("BlocosHorizontais") then
		modelo:SetAttribute("BlocosHorizontais", V.new(caixa.Size.X / grade, 0, caixa.Size.Z / grade))
	end
	modelo:SetAttribute("DimensoesV5", true)
	modelo:SetAttribute("EscalaUniforme", escala)
	return true, deslocamento
end

return M
