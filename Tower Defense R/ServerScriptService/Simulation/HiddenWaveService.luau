-- Match-scoped secret unlock. No per-enemy listeners or permanent polling loop.
local Players = game:GetService('Players')
local Rep = game:GetService('ReplicatedStorage')
local TweenService = game:GetService('TweenService')
local Match = require(script.Parent.MatchService)
local Rules = require(Rep.GameModules:WaitForChild('HiddenWaveRules'))
local info = workspace:WaitForChild('Info')
local events = Rep:WaitForChild('Events')
local remote = events:FindFirstChild('HiddenWave')
if not remote then remote = Instance.new('RemoteEvent'); remote.Name = 'HiddenWave'; remote.Parent = events end
assert(remote:IsA('RemoteEvent'), 'Events.HiddenWave must be a RemoteEvent')
local Service = {}
local state
local announced
local function announce(active)
	if announced == active then return end
	announced = active
	remote:FireAllClients(active)
end

local function closePrompt(current)
	if not current then return end
	if current.Prompt then current.Prompt.Enabled = false end
	if current.PromptConnection then current.PromptConnection:Disconnect(); current.PromptConnection = nil end
end

local function currentMatch(current)
	return state == current and Match.IsCurrent(current.Generation) and current.Map.Parent ~= nil
end

local function elapsed()
	local time = info:FindFirstChild('TotalGameTime')
	if not time then return math.huge end
	return time.Minutes.Value * 60 + time.Seconds.Value
end

local function colorPart(current, part, color, duration)
	if not part:IsA('BasePart') then return end
	if current.Colors[part] == nil then current.Colors[part] = part.Color end
	local tween = TweenService:Create(part, TweenInfo.new(duration or 2), {Color = color})
	table.insert(current.Tweens, tween)
	tween:Play()
end

function Service.Begin(map, mode, generation)
	if state then
		closePrompt(state)
		for _, tween in state.Tweens do tween:Cancel() end
		for part, color in state.Colors do if part.Parent then part.Color = color end end
	end
	state = {Map = map, Mode = mode, Generation = generation, Tweens = {}, Colors = {}}
	info:SetAttribute('HiddenWaveStarted', false)
	info:SetAttribute('HiddenWaveWon', false)
	info:SetAttribute('HiddenWaveArmed', false)
	announce(false)
	-- An authored prompt must never be usable before its unlock wave.
	local statue, prompt = Service.PrepareMap(map)
	state.Statue, state.Prompt = statue, prompt
end

function Service.PrepareMap(map)
	local statue = map:FindFirstChild('HiddenWaveStatue', true)
	local prompt = statue and statue:FindFirstChildWhichIsA('ProximityPrompt', true)
	if prompt then prompt.Enabled = false end
	return statue, prompt
end

local function promptPosition(prompt)
	local parent = prompt.Parent
	if parent and parent:IsA('Attachment') then return parent.WorldPosition end
	if parent and parent:IsA('BasePart') then return parent.Position end
	if parent and parent:IsA('Model') then return parent:GetPivot().Position end
	return nil
end

function Service.OpenStatue(wave)
	local current = state
	if not current or current.Opened or not currentMatch(current) or wave ~= Rules.UnlockWave
		or current.Map.Name ~= Rules.Map or current.Mode ~= Rules.Mode then return end
	current.Opened = true
	local prompt = current.Prompt
	if not prompt or not prompt.Parent then return end
	local templates = Rep:FindFirstChild('Mobs')
	local template = templates and templates:FindFirstChild(Rules.Enemy)
	local stats = template and template:FindFirstChild('EnemyStats')
	local root = template and (template.PrimaryPart or template:FindFirstChild('HumanoidRootPart') or template:FindFirstChildWhichIsA('BasePart'))
	if not template or not template:IsA('Model') or not root
		or not stats or not stats:FindFirstChild('Health') or not stats:FindFirstChild('MaxHealth')
		or not stats:FindFirstChild('Speed') or not stats:FindFirstChild('HipHeight') then
		warn('Hidden wave requires a valid enemy template at ReplicatedStorage.Mobs.' .. Rules.Enemy)
		return
	end
	current.PromptDeadline = Match.Now() + Rules.PromptWindow
	current.Requests = {}
	prompt.Enabled = true
	current.PromptConnection = prompt.Triggered:Connect(function(player)
		if not currentMatch(current) or current.Armed or not prompt.Enabled
			or info.Wave.Value ~= Rules.UnlockWave or Match.Now() >= current.PromptDeadline
			or info.GameSpeed.Value <= 0 or player.Parent ~= Players then return end
		local last = current.Requests[player.UserId]
		if last and os.clock() - last < 0.5 then return end
		current.Requests[player.UserId] = os.clock()
		local character = player.Character
		local root = character and character:FindFirstChild('HumanoidRootPart')
		local humanoid = character and character:FindFirstChildWhichIsA('Humanoid')
		local position = promptPosition(prompt)
		if not root or not humanoid or humanoid.Health <= 0 or not position
			or (root.Position - position).Magnitude > prompt.MaxActivationDistance + 2 then return end
		local cash = player:FindFirstChild('Cash')
		if not cash or not (cash:IsA('IntValue') or cash:IsA('NumberValue')) or cash.Value < Rules.StatueCost then
			remote:FireClient(player, 'Error', 'You need $100,000 cash to activate the statue!')
			return
		end
		-- No yielding between validation, sealing the unlock and debiting cash.
		current.Armed = true
		cash.Value -= Rules.StatueCost
		closePrompt(current)
		info:SetAttribute('HiddenWaveArmed', true)
		colorPart(current, current.Statue, Color3.fromRGB(255, 0, 0))
		for _, part in current.Statue:GetDescendants() do colorPart(current, part, Color3.fromRGB(255, 0, 0)) end
	end)
	Match.After(current.Generation, Rules.PromptWindow, function()
		if state == current then closePrompt(current) end
	end)
end

function Service.RecordKill(runtime)
	local current = state
	if not current or not currentMatch(current) or runtime.Map ~= current.Map
		or not runtime.Dead or runtime.ReachedBase then return end
	if info.Wave.Value == Rules.UnlockWave and runtime.Name == 'Swordmaster' then
		current.SwordmasterKilled = true
	elseif current.Started and info.Wave.Value == Rules.Wave and runtime.Name == Rules.Enemy then
		current.HiddenBossKilled = true
	end
end

function Service.TryStart()
	local current = state
	if not current or current.Started or not current.Armed or not current.SwordmasterKilled or not currentMatch(current) then return false end
	local lastLife = info.Modifiers:FindFirstChild('Last Life')
	if not Rules.Eligible(current.Mode, current.Map.Name, lastLife and lastLife.Value, info.Wave.Value, elapsed()) then return false end
	local recipients = {}
	for _, player in Players:GetPlayers() do
		local cash = player:FindFirstChild('Cash')
		if cash and (cash:IsA('IntValue') or cash:IsA('NumberValue')) then table.insert(recipients, cash) end
	end
	if #recipients == 0 then return false end
	current.Started = true
	closePrompt(current)
	info:SetAttribute('HiddenWaveStarted', true)
	local share = math.floor(Rules.CashPool / #recipients)
	for _, cash in recipients do cash.Value += share end
	for _, part in current.Map:GetDescendants() do
		if part.Name == 'Grass' then colorPart(current, part, Color3.fromRGB(56, 23, 23), 3) end
	end
	announce(true)
	return true
end

function Service.Complete()
	local current = state
	if not current or not current.Started or not current.HiddenBossKilled or current.Won
		or not currentMatch(current) or info.Wave.Value ~= Rules.Wave then return false end
	current.Won = true
	info:SetAttribute('HiddenWaveWon', true)
	return true
end

function Service.Close()
	closePrompt(state)
	announce(false)
end

info.GameRunning.Changed:Connect(function() if not info.GameRunning.Value then Service.Close() end end)
info.Message.Changed:Connect(function()
	if info.Message.Value == 'GAME OVER' or info.Message.Value == 'VICTORY' then Service.Close() end
end)
return Service
