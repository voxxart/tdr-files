-- Secret-wave counter presentation. One throttled worker, no cloned UI per frame.
local Rep = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local Debris = game:GetService('Debris')
local info = workspace:WaitForChild('Info')
local gui = script.Parent
local label = gui:WaitForChild('Info'):WaitForChild('Wave'):WaitForChild('Count')
local remote = Rep:WaitForChild('Events'):WaitForChild('HiddenWave')
local rules = require(Rep.GameModules:WaitForChild('HiddenWaveRules'))
local connection, original, elapsed
local frames = {'Wave 33', 'W@ve 33', 'Wave ??', 'W#ve 3?', 'Wave 33'}

local function stop()
	if connection then connection:Disconnect(); connection = nil end
	if original then
		label.Position = original.Position
		label.TextColor3 = original.Color
		label.Text = 'Wave ' .. tostring(info.Wave.Value)
		original = nil
	end
end

local function refresh()
	local active = info:GetAttribute('HiddenWaveStarted') == true and info.Wave.Value == rules.Wave
		and info.GameRunning.Value and info:GetAttribute('WaveActive') ~= false and info.Message.Value ~= 'VICTORY' and info.Message.Value ~= 'GAME OVER'
	if not active then stop(); return end
	if connection then return end
	original = {Position = label.Position, Color = label.TextColor3}
	elapsed = 0
	local frame = 0
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then return end
		elapsed %= 0.1
		frame += 1
		label.Text = frames[frame % #frames + 1]
		label.Position = original.Position + UDim2.fromOffset(math.random(-2, 2), math.random(-1, 1))
		label.TextColor3 = if frame % 5 == 0 then Color3.fromRGB(170, 0, 255) else Color3.fromRGB(255, 50, 50)
	end)
end

local function errorMessage(text)
	local area = gui.Info:FindFirstChild('Errors')
	local template = area and area:FindFirstChild('Error')
	if not template then return end
	local copy = template:Clone()
	local message = copy:FindFirstChild('Message')
	if message and message:IsA('TextLabel') then message.Text = text end
	copy.Parent = area
	copy.Visible = true
	local sounds = gui:FindFirstChild('Sounds')
	local sound = sounds and sounds:FindFirstChild('Error')
	if sound then sound:Play() end
	Debris:AddItem(copy, 3)
end

local connections = {
	remote.OnClientEvent:Connect(function(action, text)
		if action == 'Error' then errorMessage(text)
		elseif action == false then stop()
		else refresh() end
	end),
	info:GetAttributeChangedSignal('HiddenWaveStarted'):Connect(refresh),
	info:GetAttributeChangedSignal('WaveActive'):Connect(refresh),
	info.Wave.Changed:Connect(refresh),
	info.GameRunning.Changed:Connect(refresh),
	info.Message.Changed:Connect(refresh),
}
script.Destroying:Connect(function()
	stop()
	for _, c in connections do c:Disconnect() end
end)
refresh()
