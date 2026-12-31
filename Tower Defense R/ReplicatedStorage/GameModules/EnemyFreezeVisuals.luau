-- Local, fitted ice coatings. The renderer owns their lifetime; welds follow animated limbs.
local Ice = {}
Ice.Settings = {MaxActive = 32, MaxParts = 512, MaxPartsPerEnemy = 64,
	MaxCrystalsPerEnemy = 6, BuildPartsPerFrame = 72,
	SurfacePadding = 0.12, RelativePadding = 0.025, MeshPadding = 0.05,
	MaxDistance = 300, BuildsPerFrame = 2, MeltResponse = 12, StyleHz = 30}
local active, partCount, time, buildsLeft, partsLeft = 0, 0, 0, 2, 72
local excluded = {HumanoidRootPart=true, EnemyProxyRoot=true, Hitbox=true}
local bodyParts = {head=0, torso=0, uppertorso=0, lowertorso=0,
	leftarm=1, rightarm=1, leftleg=1, rightleg=1,
	leftupperarm=1, leftlowerarm=1, lefthand=1, rightupperarm=1, rightlowerarm=1, righthand=1,
	leftupperleg=1, leftlowerleg=1, leftfoot=1, rightupperleg=1, rightlowerleg=1, rightfoot=1}

local function destroy(state)
	local group = state.FreezeIce
	if not group then return end
	for _, entry in group.Parts do entry.Object:Destroy() end
	partCount -= #group.Parts
	active -= 1
	state.FreezeIce = nil
end
function Ice.Clear(state)
	destroy(state)
	state.IceRetryAt = nil
end
function Ice.BeginFrame(dt)
	time += math.max(0, dt)
	buildsLeft = Ice.Settings.BuildsPerFrame
	partsLeft = Ice.Settings.BuildPartsPerFrame
end
local function prepare(object, source, offset, parent)
	object.Name = 'EnemyLimbIce'
	object.Anchored = false
	object.Massless = true
	object.CanCollide = false
	object.CanTouch = false
	object.CanQuery = false
	object.CastShadow = false
	object.MaterialVariant = ''
	object.LocalTransparencyModifier = 0
	object.Material = Enum.Material.Ice
	object.Color = Color3.fromRGB(155, 225, 255)
	object.Reflectance = 0.12
	object.Transparency = 1
	object.CFrame = source.CFrame * offset
	local weld = Instance.new('WeldConstraint')
	weld.Part0 = source
	weld.Part1 = object
	weld.Parent = object
	object.Parent = parent
end
local function build(state)
	local model = state.Model
	if active >= Ice.Settings.MaxActive or buildsLeft <= 0 or partsLeft <= 0 or time < (state.IceRetryAt or 0) then return end
	if model:GetAttribute('LightweightEnemy') and not model:GetAttribute('EnemyVisualReady') then return end
	buildsLeft -= 1
	local candidates = {}
	for _, part in model:GetDescendants() do
		if part:IsA('BasePart') and not excluded[part.Name] and part.Transparency < 0.95
			and part.Size.Magnitude > 0.05 then
			local size = part.Size
			local name = string.lower(part.Name):gsub("[%s_]", "")
			table.insert(candidates, {Part=part, Rank=bodyParts[name] or 2,
				Area=size.X*size.Y+size.Y*size.Z+size.Z*size.X, Path=part:GetFullName()})
		end
	end
	table.sort(candidates, function(a, b)
		if a.Rank ~= b.Rank then return a.Rank < b.Rank end
		if a.Area ~= b.Area then return a.Area > b.Area end
		return a.Path < b.Path
	end)
	local available = Ice.Settings.MaxParts - partCount
	local count = math.min(#candidates, Ice.Settings.MaxPartsPerEnemy, available)
	if count <= 0 then state.IceRetryAt = time + 0.25; return end
	-- Spend the budget on body/armor coatings first; crystals use only spare slots.
	local crystals = math.min(math.ceil(count / 3), Ice.Settings.MaxCrystalsPerEnemy, available - count)
	if count + crystals > partsLeft then return end
	local group = {Parts={}, Ratio=0, Elapsed=0, Root=state.Root}
	local parent = workspace:FindFirstChild('Visual') or workspace
	for index = 1, count do
		local source = candidates[index].Part
		local shell = source:Clone()
		if not shell then continue end
		-- Retain only geometry; never copy scripts, joints, emitters, decals or textures.
		for _, child in shell:GetChildren() do
			if not child:IsA('SpecialMesh') then child:Destroy() end
		end
		if shell:IsA('MeshPart') then shell.TextureID = '' end
		local mesh = shell:FindFirstChildOfClass('SpecialMesh')
		if mesh then
			mesh.TextureId = ''
			mesh.VertexColor = Vector3.new(1, 1, 1)
			for _, child in mesh:GetChildren() do child:Destroy() end
		end
		if shell:IsA('UnionOperation') then shell.UsePartColor = true end
		prepare(shell, source, CFrame.new(), parent)
		table.insert(group.Parts, {Object=shell, Source=source, Size=source.Size, Padding=true, Mesh=mesh, MeshScale=mesh and mesh.Scale})
		-- A few angular crystals break up the smooth coating without a particle loop.
		if index % 3 == 1 and crystals > 0 then
			crystals -= 1
			local crystal = Instance.new('WedgePart')
			local size = source.Size
			local width = math.clamp(math.min(size.X, size.Y, size.Z) * 0.4, 0.15, 0.8)
			local offset = CFrame.new(size.X * 0.3, size.Y * 0.25, -size.Z * 0.5)
				* CFrame.Angles(0, math.rad((index * 71) % 90 - 45), math.rad(20))
			prepare(crystal, source, offset, parent)
			table.insert(group.Parts, {Object=crystal, Source=source, Size=Vector3.new(width, width * 1.6, width)})
		end
	end
	if #group.Parts == 0 then state.IceRetryAt = time + 0.25; return end
	state.FreezeIce = group
	active += 1
	partCount += #group.Parts
	partsLeft -= #group.Parts
end
function Ice.Update(state, cframe, cameraPosition, dt)
	local model = state.Model
	local frozen = model:GetAttribute('Frozen') == true
	local coated = model:GetAttribute('FreezeCoated') == true
	local target = if frozen then 1 else if coated then model:GetAttribute('FreezeRatio') or 0 else 0
	target = math.clamp(target, 0, 1)
	local visible = target > 0 or state.FreezeIce ~= nil
	if visible and cameraPosition then
		local delta = cframe.Position - cameraPosition
		visible = delta:Dot(delta) <= Ice.Settings.MaxDistance ^ 2
	end
	if not visible then destroy(state); return end
	if not state.FreezeIce and target > 0 then build(state) end
	local group = state.FreezeIce
	if not group then return end
	if group.Root ~= state.Root then destroy(state); return end
	group.Elapsed += math.max(0, dt or 1/60)
	if group.Elapsed < 1 / Ice.Settings.StyleHz then return end
	local blend = 1 - math.exp(-Ice.Settings.MeltResponse * group.Elapsed)
	group.Elapsed = 0
	group.Ratio += (target - group.Ratio) * blend
	if math.abs(group.Ratio - target) < 0.0005 then group.Ratio = target end
	if target == 0 and group.Ratio < 0.005 then destroy(state); return end
	local ratio = math.round(group.Ratio * 1000) / 1000
	for _, entry in group.Parts do
		if not entry.Source:IsDescendantOf(model) or entry.Source.Transparency >= 0.95 or not entry.Object.Parent then destroy(state); return end
	end
	if group.StyledRatio == ratio then return end
	group.StyledRatio = ratio
	for _, entry in group.Parts do
		local object = entry.Object
		if entry.Mesh then entry.Mesh.Scale = entry.MeshScale * (1 + Ice.Settings.MeshPadding * ratio) end
		object.Transparency = 1 - (if entry.Padding then 0.62 else 0.78) * ratio ^ 0.7
		object.Size = if entry.Padding then entry.Size + (entry.Size * Ice.Settings.RelativePadding
				+ Vector3.new(Ice.Settings.SurfacePadding, Ice.Settings.SurfacePadding, Ice.Settings.SurfacePadding)) * ratio
			else entry.Size * math.max(0.02, ratio ^ 0.5)
	end
end
return Ice
