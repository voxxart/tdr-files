-- ServerScriptService/ElevatorManager
-- Remove/disable the old server Scripts inside each elevator.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local elevatorFolder = workspace:WaitForChild("Elevators")
local elevatorEvent = ReplicatedStorage:WaitForChild("Elevator")       -- existing join/leave event
local movingEvent = ReplicatedStorage:WaitForChild("MovingElevator") -- existing teleport animation event

-- Optional event for the client to close its UI if a teleport fails.
local statusEvent = ReplicatedStorage:FindFirstChild("ElevatorStatus")
if not statusEvent then
	statusEvent = Instance.new("RemoteEvent")
	statusEvent.Name = "ElevatorStatus"
	statusEvent.Parent = ReplicatedStorage
end

local DEFAULT_PLACE_ID = 133424924811251
local COUNTDOWN_SECONDS = 20
local SAME_ELEVATOR_REENTER_DELAY = 0.2
local REQUEST_RETRIES = 3
local LATE_RETRIES = 2
local TELEPORT_TIMEOUT = 45

local GREEN = Color3.fromRGB(85, 255, 127)
local RED = Color3.fromRGB(255, 89, 89)

local states = {}               -- [elevator Model] = state
local playerElevator = {}       -- [Player] = state; authoritative queue membership
local blockedUntil = {}         -- [Player] = {state = elevatorState, untilTime = timestamp}
-- Blocks only immediate reentry to the elevator just exited.

local function maxPlayers(state)
	return math.clamp(math.floor(state.maxValue.Value), 1, 50)
end

local function updateVisuals(state)
	if state.disabled then
		return
	end

	local count = #state.players
	state.currentValue.Value = count
	state.display.PlayerCount.Text = string.format("%d/%d Players", count, maxPlayers(state))

	local color = count >= maxPlayers(state) and RED or GREEN
	if state.neon then
		state.neon.Color = color
	end
	for _, beam in ipairs(state.beams) do
		beam.Color = ColorSequence.new(color)
	end

	if state.phase == "idle" then
		state.display.TimeUntilTeleport.Text = "Waiting For Players"
	end
end

local function isAlive(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character ~= nil and character.Parent ~= nil
		and humanoid ~= nil and humanoid.Health > 0, humanoid
end

local function moveCharacter(player, target)
	local character = player.Character
	if not character or not character.Parent then
		return false
	end
	local success, err = pcall(function()
		character:PivotTo(target.CFrame)
	end)
	if not success then
		warn("[Elevators] Could not move", player.Name, err)
	end
	return success
end

local function clearElevatorNumber(player)
	local number = player:FindFirstChild("ElevatorNumber")
	if number then
		number:Destroy()
	end
end

local function removePlayer(player, moveOut, failure)
	local state = playerElevator[player]
	if not state then
		return
	end
	playerElevator[player] = nil
	blockedUntil[player] = {
		state = state,
		untilTime = os.clock() + SAME_ELEVATOR_REENTER_DELAY,
	}

	local connection = state.deathConnections[player]
	if connection then
		connection:Disconnect()
		state.deathConnections[player] = nil
	end
	state.retryCount[player] = nil
	state.retryPending[player] = nil

	local index = table.find(state.players, player)
	if index then
		table.remove(state.players, index)
	end
	clearElevatorNumber(player)

	if moveOut and player.Parent == Players then
		moveCharacter(player, state.teleportOut)
	end

	-- Cancel an empty countdown, or finish a batch once everybody has left.
	if #state.players == 0 then
		if state.phase == "countdown" then
			state.countdownToken += 1
		elseif state.phase == "teleporting" then
			state.batchToken += 1
			state.reservedId = nil
			state.targetPlaceId = nil
		end
		state.phase = "idle"
	end

	updateVisuals(state)

	if failure and player.Parent == Players then
		statusEvent:FireClient(player, "TeleportFailed")
	end
end

local function beginTeleport(state)
	if state.disabled or state.phase ~= "countdown" then
		return
	end

	-- Remove invalid participants before taking the final group snapshot.
	for _, player in ipairs(table.clone(state.players)) do
		if player.Parent ~= Players or not isAlive(player) then
			removePlayer(player, false, false)
		end
	end
	if #state.players == 0 or state.phase ~= "countdown" then
		return
	end

	state.phase = "teleporting"  -- nobody can enter/leave via the UI after this point
	state.batchToken += 1
	local batchToken = state.batchToken
	local reservedId = HttpService:GenerateGUID(false)
	state.reservedId = reservedId

	-- Optional Config.PlaceId NumberValue overrides the default destination.
	local customPlace = state.config:FindFirstChild("PlaceId")
	local placeId = customPlace and customPlace.Value or DEFAULT_PLACE_ID
	state.targetPlaceId = placeId

	state.display.TimeUntilTeleport.Text = "Teleporting Players"
	for _, player in ipairs(state.players) do
		movingEvent:FireClient(player)
	end

	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = reservedId

	-- If Roblox accepts the request but somebody never leaves, release them.
	task.delay(TELEPORT_TIMEOUT, function()
		if state.phase ~= "teleporting" or state.batchToken ~= batchToken then
			return
		end
		warn("[Elevators] Teleport timed out:", state.model:GetFullName())
		for _, player in ipairs(table.clone(state.players)) do
			removePlayer(player, true, true)
		end
	end)

	for attempt = 1, REQUEST_RETRIES do
		if state.phase ~= "teleporting" or state.batchToken ~= batchToken then
			return
		end

		local group = {}
		for _, player in ipairs(state.players) do
			if playerElevator[player] == state and player.Parent == Players then
				table.insert(group, player)
			end
		end
		if #group == 0 then
			return
		end

  local savedGroup={}
  for _,player in group do
   local store=_G.ShopServer
   local ok,saved=pcall(function() return store and store.SavePlayerData and store.SavePlayerData(player) end)
   if ok and saved==true and player.Parent==Players and playerElevator[player]==state then table.insert(savedGroup,player)
   else removePlayer(player,true,true) end
  end
  group={}
  for _,player in savedGroup do
   if player.Parent==Players and playerElevator[player]==state and isAlive(player) then table.insert(group,player) end
  end
  if #group==0 or state.phase~="teleporting" or state.batchToken~=batchToken then return end
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(placeId, group, options)
		end)
		if ok then
			return -- request initiated; PlayerRemoving/TeleportInitFailed will finish cleanup
		end

		warn(string.format("[Elevators] Teleport request %d/%d failed: %s",
			attempt, REQUEST_RETRIES, tostring(err)))
		if attempt < REQUEST_RETRIES then
			task.wait(2)
		end
	end

	if state.phase == "teleporting" and state.batchToken == batchToken then
		for _, player in ipairs(table.clone(state.players)) do
			removePlayer(player, true, true)
		end
	end
end

local function startCountdown(state)
	if state.disabled or state.phase ~= "idle" or #state.players == 0 then
		return
	end
	state.phase = "countdown"
	state.countdownToken += 1
	local token = state.countdownToken

	task.spawn(function()
		for seconds = COUNTDOWN_SECONDS, 1, -1 do
			if state.disabled or state.phase ~= "countdown"
				or state.countdownToken ~= token or #state.players == 0 then
				return
			end
			state.display.TimeUntilTeleport.Text = "Teleporting In: " .. seconds
			task.wait(1)
		end
		if not state.disabled and state.phase == "countdown"
			and state.countdownToken == token and #state.players > 0 then
			beginTeleport(state)
		end
	end)
end

local function enterPlayer(player, state)
	if state.disabled or state.phase == "teleporting" then
		return
	end
	-- A player can enter a different elevator immediately after exiting one.
	-- Only the elevator they just left is briefly blocked to prevent
	-- TeleportOut/physics touches from re-enqueueing them instantly.
	if playerElevator[player] then
		return
	end
	local block = blockedUntil[player]
	if block and block.state == state and os.clock() < block.untilTime then
		return
	end
	if #state.players >= maxPlayers(state) then
		return
	end
	local alive, humanoid = isAlive(player)
	if not alive then
		return
	end

	-- Save membership before moving the character, so extra Touched events
	-- cannot enqueue the same player multiple times.
	playerElevator[player] = state
	table.insert(state.players, player)
	state.deathConnections[player] = humanoid.Died:Connect(function()
		removePlayer(player, false, false)
	end)

	-- Keep the NumberValue for compatibility with your existing client UI.
	local number = player:FindFirstChild("ElevatorNumber")
	if number and not number:IsA("NumberValue") then
		number:Destroy()
		number = nil
	end
	if not number then
		number = Instance.new("NumberValue")
		number.Name = "ElevatorNumber"
		number.Parent = player
	end
	number.Value = state.elevatorNumber.Value

	if not moveCharacter(player, state.teleportIn) then
		removePlayer(player, false, false)
		return
	end

	updateVisuals(state)
	elevatorEvent:FireClient(player, state.model) -- existing 'entered elevator' signal
	startCountdown(state)
end

local function registerElevator(model)
	if not model:IsA("Model") or model.Name ~= "Elevator" or states[model] then
		return
	end

	local config = model:FindFirstChild("Config")
	local platform = model:FindFirstChild("Platform")
	local main = platform and platform:FindFirstChild("Main")
	local display = main and main:FindFirstChild("Display")
	local entrance = model:FindFirstChild("Entrance")
	local teleportIn = model:FindFirstChild("TeleportIn")
	local teleportOut = model:FindFirstChild("TeleportOut")
	local maxValue = config and config:FindFirstChild("MaxPlayers")
	local currentValue = config and config:FindFirstChild("Current")
	local elevatorNumber = config and config:FindFirstChild("ElevatorNumber")

	if not (display and display:FindFirstChild("PlayerCount")
		and display:FindFirstChild("TimeUntilTeleport") and entrance
		and teleportIn and teleportOut and maxValue and currentValue
		and elevatorNumber) then
		warn("[Elevators] Missing required parts/values in:", model:GetFullName())
		return
	end

	local beams = {}
	for _, name in ipairs({"one", "two", "three", "four"}) do
		local section = model:FindFirstChild(name)
		local beam = section and section:FindFirstChild("Beam")
		if beam and beam:IsA("Beam") then
			table.insert(beams, beam)
		end
	end

	local state = {
		model = model,
		config = config,
		entrance = entrance,
		teleportIn = teleportIn,
		teleportOut = teleportOut,
		display = display,
		neon = platform:FindFirstChild("Neon"),
		beams = beams,
		maxValue = maxValue,
		currentValue = currentValue,
		elevatorNumber = elevatorNumber,
		players = {},
		deathConnections = {},
		retryCount = {},
		retryPending = {},
		phase = "idle",
		countdownToken = 0,
		batchToken = 0,
		disabled = false,
	}
	states[model] = state
	updateVisuals(state)

	maxValue:GetPropertyChangedSignal("Value"):Connect(function()
		updateVisuals(state)
	end)

	state.touchConnection = entrance.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and player.Character == character then
			enterPlayer(player, state)
		end
	end)
end

-- One server-side listener for ALL elevator exit buttons.
elevatorEvent.OnServerEvent:Connect(function(player)
	local state = playerElevator[player]
	if not state or state.phase == "teleporting" then
		return
	end
	removePlayer(player, true, false)
end)

-- Handle failures that happen AFTER TeleportAsync returned successfully.
TeleportService.TeleportInitFailed:Connect(function(player, result, message, placeId, options)
	local state = playerElevator[player]
	if not state or state.phase ~= "teleporting" then
		return
	end
	if placeId ~= state.targetPlaceId or not options
		or options.ReservedServerId ~= state.reservedId then
		return -- not this manager's teleport batch
	end
	if state.retryPending[player] then
		return
	end

	local attempts = state.retryCount[player] or 0
	if (result ~= Enum.TeleportResult.Failure and result ~= Enum.TeleportResult.Flooded)
		or attempts >= LATE_RETRIES then
		warn("[Elevators] Could not teleport", player.Name, result.Name, message)
		removePlayer(player, true, true)
		return
	end

	state.retryCount[player] = attempts + 1
	state.retryPending[player] = true
	local batchToken = state.batchToken
	local delaySeconds = result == Enum.TeleportResult.Flooded and 5 or 2

	task.delay(delaySeconds, function()
		if playerElevator[player] ~= state or state.phase ~= "teleporting"
			or state.batchToken ~= batchToken then
			return
		end
		state.retryPending[player] = nil
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(placeId, {player}, options)
		end)
		if not ok then
			warn("[Elevators] Retry failed for", player.Name, err)
			removePlayer(player, true, true)
		end
	end)
end)

local function bindPlayer(player)
	player.CharacterRemoving:Connect(function()
		if playerElevator[player] then
			removePlayer(player, false, false)
		end
	end)
end

for _, player in ipairs(Players:GetPlayers()) do
	bindPlayer(player)
end
Players.PlayerAdded:Connect(bindPlayer)
Players.PlayerRemoving:Connect(function(player)
	removePlayer(player, false, false)
	blockedUntil[player] = nil
end)

for _, model in ipairs(elevatorFolder:GetChildren()) do
	registerElevator(model)
end

elevatorFolder.ChildAdded:Connect(function(model)
	task.defer(registerElevator, model)
end)

elevatorFolder.ChildRemoved:Connect(function(model)
	local state = states[model]
	if not state then
		return
	end
	state.disabled = true
	states[model] = nil
	if state.touchConnection then
		state.touchConnection:Disconnect()
	end
	for _, player in ipairs(table.clone(state.players)) do
		removePlayer(player, true, false)
	end
end)
