-- Client-only ice shells, owned by EnemyRenderer. No connections or background tasks.
local Ice = {}
Ice.Settings = {MaxActive = 64, MaxDistance = 300}
local active = 0

function Ice.Clear(state)
	if state.FreezeShell then
		state.FreezeShell:Destroy()
		state.FreezeShell = nil
		state.FreezeShellOffset = nil
		active -= 1
	end
end

function Ice.Update(state, cframe, cameraPosition)
	local model = state.Model
	local visible = model:GetAttribute('Frozen') == true
	if visible and cameraPosition then
		local delta = cframe.Position - cameraPosition
		visible = delta:Dot(delta) <= Ice.Settings.MaxDistance ^ 2
	end
	if not visible then Ice.Clear(state); return end
	if not state.FreezeShell then
		if active >= Ice.Settings.MaxActive or not model:GetAttribute('EnemyVisualReady')
			and model:GetAttribute('LightweightEnemy') then return end
		local box, size = model:GetBoundingBox()
		state.FreezeShellOffset = state.Root.CFrame:ToObjectSpace(box)
		local shell = Instance.new('Part')
		shell.Name = 'EnemyFreezeIce'
		shell.Size = size + Vector3.new(0.35, 0.35, 0.35)
		shell.Anchored = true
		shell.CanCollide = false
		shell.CanTouch = false
		shell.CanQuery = false
		shell.CastShadow = false
		shell.Material = Enum.Material.Ice
		shell.Color = Color3.fromRGB(155, 225, 255)
		shell.Transparency = 0.65
		shell.CFrame = cframe * state.FreezeShellOffset
		shell.Parent = workspace:FindFirstChild('Visual') or workspace
		state.FreezeShell = shell
		active += 1
	end
	state.FreezeShell.CFrame = cframe * state.FreezeShellOffset
end

return Ice
