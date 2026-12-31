-- Bounded, game-time freeze state. Updated by the existing enemy simulation.
local Freeze = {}
Freeze.Settings = {
	ThresholdRatio = 0.5,
	ThawDelay = 2.5,
	FrozenHold = 2.5,
	ThawRate = 0.02, -- Fraction of the threshold lost per game second.
	FrozenThawMultiplier = 2.5,
}

local function setFrozen(runtime, frozen, now)
	if runtime.Frozen == frozen then return end
	runtime.Frozen = frozen
	if frozen then
		if not runtime.FreezeCoated then
			runtime.FreezeCoated = true
			if runtime.Model then runtime.Model:SetAttribute('FreezeCoated', true) end
		end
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
	-- Full freeze latches the faster thaw rate for this entire buildup cycle.
	-- FreezeCoated resets only when buildup reaches zero, including between hits.
	if runtime.FreezeCoated then rate *= Freeze.Settings.FrozenThawMultiplier end
	if rate <= 0 then return end
	local remainder = runtime.FreezeThawRemainder or 0
	if runtime.Frozen then
		local frozenRate = rate
		if frozenRate <= 0 then return end
		local releaseAfter = (1 - remainder) / frozenRate
		if elapsed + 1e-9 < releaseAfter then
			runtime.FreezeThawRemainder = remainder + elapsed * frozenRate
			return
		end
		-- The first whole point lost releases full freeze. Remaining frame time
		-- keeps the latched rate, keeping coarse/fine updates equivalent.
		amount = math.max(0, amount - 1)
		runtime.FreezeAmount = amount
		setFrozen(runtime, false, now - elapsed + releaseAfter)
		elapsed = math.max(0, elapsed - releaseAfter)
		remainder = 0
	end
	local loss = elapsed * rate + remainder
	local whole = math.floor(loss + 1e-9)
	runtime.FreezeThawRemainder = math.max(0, loss - whole)
	runtime.FreezeAmount = math.max(0, amount - whole)
	if runtime.FreezeAmount == 0 then
		if runtime.FreezeCoated then
			runtime.FreezeCoated = false
			if runtime.Model then runtime.Model:SetAttribute('FreezeCoated', false) end
		end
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

function Freeze.Progress(runtime)
	local amount = runtime.FreezeAmount or 0
	if amount <= 0 then return 0 end
	local threshold = Freeze.Threshold(runtime)
	return if threshold > 0 then math.clamp(amount / threshold, 0, 1) else 0
end

function Freeze.SpeedMultiplier(runtime)
	return if runtime.Frozen then 0 else 1 - Freeze.Progress(runtime)
end

return Freeze
