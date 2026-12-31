-- Shared tier reads and display. Constant work, with no per-enemy listeners or allocations.
local Resistance = {}
local romans = {'I', 'II', 'III', 'IV', 'V', 'VI'}
local effectiveness = {0.8, 0.6, 0.4, 0.2, 0.01, 0}

local function tier(stats, markerName, valueName)
	local marker = stats and stats:FindFirstChild(markerName)
	if not marker or (marker:IsA('BoolValue') and marker.Value ~= true) then return 0 end
	local value = stats:FindFirstChild(valueName)
	-- Old templates retain their previous full immunity until a tier is authored.
	if not value or not value:IsA('IntValue') then return 6 end
	return math.clamp(value.Value, 1, 6)
end

function Resistance.ArmorTier(stats) return tier(stats, 'Lead', 'ArmorValue') end
function Resistance.StunTier(stats) return tier(stats, 'NoStun', 'StunValue') end
function Resistance.FreezeTier(stats) return tier(stats, 'NoFreeze', 'FreezeValue') end
function Resistance.FreezeAmount(stats, amount)
	return math.max(0, amount) * (effectiveness[Resistance.FreezeTier(stats)] or 1)
end
function Resistance.Roman(value) return romans[value] or '' end

function Resistance.LeadDetection(config, override)
	local value = override and override:FindFirstChild('LeadDetection')
	if not value then value = config and config:FindFirstChild('LeadDetection') end
	return value ~= nil and value.Value == true
end

function Resistance.CanDamage(stats, detectsLead)
	return detectsLead == true or Resistance.ArmorTier(stats) < 6
end

function Resistance.Damage(stats, amount, detectsLead)
	if amount <= 0 then return 0 end
	if detectsLead == true then return amount end
	local level = Resistance.ArmorTier(stats)
	if level == 0 then return amount end
	return math.round(amount * effectiveness[level])
end

function Resistance.StunDuration(stats, duration, legacyImmune)
	local level = Resistance.StunTier(stats)
	if level == 0 and legacyImmune and not (stats and stats:FindFirstChild('NoStun')) then level = 6 end
	return math.max(0, duration) * (effectiveness[level] or 1)
end

return Resistance
