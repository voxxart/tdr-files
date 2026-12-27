local Settings = require(script.Parent.SwordmasterSettings)
local Motion = {}

-- Clockwise whole turns, with zero velocity at both ends. Used by EnemyRenderer
-- so a second render loop never fights it for the boss's root CFrame.
function Motion.Angle(name, elapsed)
	local cfg = Settings.Abilities[name]
	if not cfg or not cfg.Turns then return nil end
	local first = name == 'Rage' and cfg.BeamStart or cfg.ImpactAt
	local last = name == 'Rage' and cfg.BeamEnd or cfg.Duration
	if elapsed <= first or elapsed >= last then return 0 end
	local progress = (elapsed - first) / (last - first)
	local eased = progress - math.sin(progress * math.pi * 2) / (math.pi * 2)
	return -math.pi * 2 * cfg.Turns * eased
end

return Motion
