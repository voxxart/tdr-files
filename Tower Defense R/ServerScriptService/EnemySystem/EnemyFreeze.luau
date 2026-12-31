-- Bounded, game-time freeze state. Updated by the existing enemy simulation.
local Freeze = {}
Freeze.Settings = {
	ThresholdRatio = 0.5,
	ThawDelay = 5,
	FrozenHold = 5,
	ThawRate = 0.02, -- Fraction of the threshold lost per game second.
	FrozenThawMultiplier = 2.5,
}

local function setFrozen(runtime, frozen, now)
	if runtime.Frozen == frozen then return end
	runtime.Frozen = frozen
	if frozen then
		runtime.FreezePausedAt = now
		runtime.FreezeThawAt = now + Freeze.Settings.FrozenHold
	else
		runtime.FreezePausedTotal = (runtime.FreezePausedTotal or 0) + now - runtime.FreezePausedAt
		runtime.FreezePausedAt = nil
		if runtime.ActionClock then runtime.ActionClock.Resume() end
	end
	if runtime.Model then runtime.Model:SetAttribute('Frozen', frozen) end
	if runtime.OnFreezeChanged then runtime.OnFreezeChanged(frozen) end
end

function Freeze.Threshold(runtime)
	return math.max(0, runtime.MaxHealth or 0) * Freeze.Settings.ThresholdRatio
end

function Freeze.Update(runtime, now)
	local amount = runtime.FreezeAmount or 0
	if amount <= 0 then return end
	local previous = runtime.FreezeUpdatedAt or now
	runtime.FreezeUpdatedAt = now
	local elapsed = now - math.max(previous, runtime.FreezeThawAt or now)
	if elapsed <= 0 then return end
	local rate = Freeze.Threshold(runtime) * Freeze.Settings.ThawRate
	if runtime.Frozen then rate *= Freeze.Settings.FrozenThawMultiplier end
	if rate <= 0 then return end
	local remainder = runtime.FreezeThawRemainder or 0
	local loss = elapsed * rate + remainder
	local whole = math.floor(loss + 1e-9)
	runtime.FreezeThawRemainder = math.max(0, loss - whole)
	local timeToEmpty = (math.ceil(amount) - remainder) / rate
	runtime.FreezeAmount = math.max(0, amount - whole)
	if runtime.FreezeAmount == 0 then
		-- Use the precise crossing time so frame stalls do not extend the action pause.
		if runtime.Frozen then setFrozen(runtime, false, now - elapsed + timeToEmpty) end
		runtime.FreezeThawAt = nil
		runtime.FreezeThawRemainder = 0
	end
end

function Freeze.Add(runtime, amount, now)
	if not runtime or runtime.Dead or runtime.Cleaned or type(amount) ~= 'number'
		or amount ~= amount or amount <= 0 or amount == math.huge then return false end
	local threshold = Freeze.Threshold(runtime)
	if threshold <= 0 or threshold == math.huge then return false end
	Freeze.Update(runtime, now)
	local previous = runtime.FreezeAmount or 0
	runtime.FreezeAmount = math.min(threshold, previous + amount)
	runtime.FreezeUpdatedAt = now
	runtime.FreezeThawRemainder = 0
	if not runtime.Frozen and runtime.FreezeAmount >= threshold then setFrozen(runtime, true, now) end
	runtime.FreezeThawAt = now + (if runtime.Frozen then Freeze.Settings.FrozenHold else Freeze.Settings.ThawDelay)
	return true
end

function Freeze.SpeedMultiplier(runtime)
	if runtime.Frozen then return 0 end
	local amount = runtime.FreezeAmount or 0
	if amount <= 0 then return 1 end
	local threshold = Freeze.Threshold(runtime)
	return if threshold > 0 then 1 - math.clamp(amount / threshold, 0, 1) else 1
end

return Freeze
