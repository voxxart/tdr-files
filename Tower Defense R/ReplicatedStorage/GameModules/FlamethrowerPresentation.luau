-- One client worker for active flame bursts. Swapping upgrade assets releases the old pair.
local RunService = game:GetService('RunService')
local Flames = {}
Flames.__index = Flames

function Flames.new(getSpeed, isRunning)
	return setmetatable({States = {}, GetSpeed = getSpeed, IsRunning = isRunning}, Flames)
end

function Flames:Stop(tower)
	local state = self.States[tower]
	if not state then return end
	self.States[tower] = nil
	if state.Emitter and state.Emitter.Parent then state.Emitter.Enabled = false end
	if state.Sound and state.Sound.Parent then state.Sound:Stop() end
	if not next(self.States) and self.Connection then
		self.Connection:Disconnect()
		self.Connection = nil
	end
end

local function canAttack(tower)
	local config = tower.Parent and tower:FindFirstChild('Config')
	if not config or config:FindFirstChild('Stunned') or tower:GetAttribute('Dead') == true then return false end
	local health = config:FindFirstChild('Health')
	local value = health and health:FindFirstChild('HealthValue')
	return not value or value.Value > 0
end

function Flames:Step(dt)
	local speed = self.GetSpeed()
	local running = speed > 0 and self.IsRunning()
	for tower, state in self.States do
		state.Remaining -= dt * math.max(speed, 0)
		if not running or not canAttack(tower) or state.Remaining <= 0
			or (state.Sound and not state.Sound.Parent) or (state.Emitter and not state.Emitter.Parent) then
			self:Stop(tower)
		elseif state.Sound then
			state.Sound.PlaybackSpeed = speed
		end
	end
end

function Flames:Pulse(tower, sound, emitter, duration)
	local state = self.States[tower]
	-- Always stop old references before replacing them; a looping old sound can
	-- otherwise keep playing after the new upgrade's burst has finished.
	if state and (state.Sound ~= sound or state.Emitter ~= emitter) then self:Stop(tower); state = nil end
	if self.Destroyed or not canAttack(tower) or self.GetSpeed() <= 0 or not self.IsRunning() then
		self:Stop(tower)
		return
	end
	if not sound and not emitter then self:Stop(tower); return end
	if not state then state = {Sound = sound, Emitter = emitter}; self.States[tower] = state end
	state.Remaining = duration or 0.75
	if emitter then emitter.Enabled = true end
	if sound then
		sound.PlaybackSpeed = self.GetSpeed()
		if not sound.IsPlaying then sound:Play() end
	end
	if not self.Connection then
		self.Connection = RunService.Heartbeat:Connect(function(dt) self:Step(dt) end)
	end
end

function Flames:Destroy()
	self.Destroyed = true
	local towers = {}
	for tower in self.States do table.insert(towers, tower) end
	for _, tower in towers do self:Stop(tower) end
end

return Flames
