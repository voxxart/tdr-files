local EnemyRuntime = require(game.ServerScriptService.EnemySystem.EnemyRuntime)
local Profiles = require(game.ReplicatedStorage.GameModules.CombatProfiles)
local Resistance = require(game.ReplicatedStorage.GameModules:WaitForChild('EnemyResistance'))
local Damage = {}
local questHit
function Damage.BindQuestHit(callback) questHit=callback end
function Damage.CanDamage(target, config, override)
	return Resistance.CanDamage(target:FindFirstChild('EnemyStats'), Resistance.LeadDetection(config, override))
end
function Damage.Amount(stats, config, amount, defenseName, override)
	local defense = defenseName ~= false and stats:FindFirstChild(defenseName or 'Defense')
	local value = defense and defense:FindFirstChild('DefenseValue')
	if value then amount = math.round(amount / (1 + value.Value)) end
	return Resistance.Damage(stats, amount, Resistance.LeadDetection(config, override))
end
function Damage.Apply(target, config, amount, defenseName, override)
	local stats = target:FindFirstChild('EnemyStats')
	local health = stats and stats:FindFirstChild('Health')
	if not health or health.Value <= 0 or stats:FindFirstChild('Invincible') then return false, 0 end
	amount = Damage.Amount(stats, config, amount, defenseName, override)
	if amount <= 0 then return false, 0 end
	local damageType = config:FindFirstChild('DamageType')
	local kind = Profiles.Resolve('', damageType and damageType.Value)
	local runtime = EnemyRuntime.Get(target)
	if runtime then runtime.LastDamageType = kind end
	local shield = stats:FindFirstChild('ShieldHealth')
	if shield and shield.Health.Value > 0 then
		local actual = math.min(amount, shield.Health.Value)
		shield.Health.Value = math.max(0, shield.Health.Value - amount)
		if questHit then questHit(config,target,actual,kind) end
		return false, actual
	end
	local actual = math.min(amount, health.Value)
	health.Value = math.max(0, health.Value - amount)
	if questHit then questHit(config,target,actual,kind) end
	return true, actual
end
return Damage
