-- Per-enemy action time excludes frozen time; the match clock keeps advancing.
local Clock = {}
function Clock.new(context)
	local api = {Capture = context.Capture, IsCurrent = context.IsCurrent}
	function api.Now()
		local now = context.Now()
		local runtime = context.Runtime()
		if not runtime then return now end
		return now - (runtime.FreezePausedTotal or 0)
			- (if runtime.FreezePausedAt then now - runtime.FreezePausedAt else 0)
	end
	function api.Wait(generation, seconds, active)
		local deadline = api.Now() + math.max(0, seconds or 0)
		while api.IsCurrent(generation) and (not active or active()) do
			local runtime = context.Runtime()
			if not runtime or runtime.Dead or runtime.Cleaned then return false end
			if not runtime.Frozen and api.Now() >= deadline then return true end
			context.Tick()
		end
		return false
	end
	local parked = {}
	function api.After(generation, seconds, callback)
		if not api.IsCurrent(generation) then return nil end
		local deadline = api.Now() + math.max(0, seconds or 0)
		local token = {}
		local cancelled, cancelTimer = false, nil
		local schedule
		schedule = function()
			if cancelled or not api.IsCurrent(generation) then parked[token] = nil; return end
			local runtime = context.Runtime()
			if not runtime or runtime.Dead or runtime.Cleaned then parked[token] = nil; return end
			if runtime.Frozen then parked[token] = schedule; return end
			parked[token] = nil
			cancelTimer = context.After(generation, math.max(0, deadline - api.Now()), function()
				cancelTimer = nil
				local current = context.Runtime()
				if cancelled or not current or current.Dead or current.Cleaned then return end
				if current.Frozen or api.Now() < deadline then schedule()
				else callback() end
			end)
		end
		schedule()
		return function()
			if cancelled then return end
			cancelled = true; parked[token] = nil
			if cancelTimer then cancelTimer(); cancelTimer = nil end
		end
	end
	function api.Resume()
		-- Reschedule only the timers that reached their deadline during the freeze.
		for token, schedule in parked do parked[token] = nil; schedule() end
	end
	return api
end
return Clock
