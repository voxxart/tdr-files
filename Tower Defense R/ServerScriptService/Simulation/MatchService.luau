local RunService = game:GetService('RunService')
local MatchClock = require(script.Parent.MatchClock)
local MatchRewards = require(script.Parent.MatchRewards)
local Info = workspace:WaitForChild('Info')
local Running = Info:WaitForChild('GameRunning')
local Speed = Info:WaitForChild('GameSpeed')
local Message = Info:WaitForChild('Message')
local clock = MatchClock.new()
local MatchService = {}
local observedRunning = false

function MatchService.Begin()
	observedRunning = true
	local generation = clock:Begin()
 MatchRewards.Begin(generation)
	Running.Value = true
	return generation
end

function MatchService.Capture()
	return clock.Generation
end

function MatchService.IsCurrent(generation)
	return clock:IsCurrent(generation) and Running.Value
		and Message.Value ~= 'GAME OVER' and Message.Value ~= 'VICTORY'
end

function MatchService.Now()
	return clock.Time
end

local EnemyClock = require(script.Parent.EnemyActionClock)
function MatchService.ForEnemy(enemy)
	local Runtime = require(game.ServerScriptService.EnemySystem.EnemyRuntime)
	local runtime = Runtime.Get(enemy)
	if runtime and runtime.ActionClock then return runtime.ActionClock end
	local cached = EnemyClock.new({
		Now = MatchService.Now, Capture = MatchService.Capture, IsCurrent = MatchService.IsCurrent,
		Runtime = function() return Runtime.Get(enemy) end,
		Tick = function() RunService.Heartbeat:Wait() end,
		After = MatchService.After,
	})
	if runtime then runtime.ActionClock = cached end
	return cached
end

function MatchService.Wait(generation, seconds, canContinue)
	local deadline = clock.Time + math.max(seconds or 0, 0)
	while MatchService.IsCurrent(generation) and (not canContinue or canContinue()) and clock.Time < deadline do
		RunService.Heartbeat:Wait()
	end
	return MatchService.IsCurrent(generation) and (not canContinue or canContinue())
end

function MatchService.After(generation, seconds, callback)
	-- Callbacks must not yield. Use Wait in existing yielding workflows instead.
	if not MatchService.IsCurrent(generation) then return nil end
	return clock:After(generation, seconds, function()
		if MatchService.IsCurrent(generation) then callback() end
	end)
end

local function runningChanged()
	if Running.Value and not observedRunning then
		MatchRewards.Begin(clock:Begin())
	elseif not Running.Value then
		clock:Stop()
	end
	observedRunning = Running.Value
end
local function messageChanged()
	if Message.Value == 'GAME OVER' or Message.Value == 'VICTORY' then
		clock:Stop()
	end
end
Running.Changed:Connect(runningChanged)
Message.Changed:Connect(messageChanged)
runningChanged()
messageChanged()
RunService.Heartbeat:Connect(function(dt)
	-- Inspect values directly as well as signals (Studio can defer signals).
	if not Running.Value or Message.Value == 'GAME OVER' or Message.Value == 'VICTORY' then
		clock:Stop()
		return
	end
	local speed = Speed.Value
	if speed ~= speed or speed < 0 or speed == math.huge then speed = 0 end
	clock:Advance(dt, speed)
end)

return MatchService
