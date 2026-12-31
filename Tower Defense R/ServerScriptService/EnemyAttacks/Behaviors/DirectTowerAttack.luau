local Rep = game:GetService('ReplicatedStorage')
local Match = require(game.ServerScriptService.Simulation.MatchService)
local Amount = require(game.ServerScriptService.Simulation.DamageAmount)
local Targeting = require(script.Parent.Parent.Targeting.NearestTower)
local Damage = require(script.Parent.TowerDamage)
local StunLifetime = require(game.ServerScriptService.TowerSystem.StunLifetime)
local Mob = require(game.ServerScriptService.Main.Mob)
local Towers = workspace:WaitForChild('Towers')
local Attack = {}

local function dealDamage(target, definition, generation)
	if not Targeting.Valid(target, Towers) then return end
	local flatDamage = if workspace.Info.Modifiers['Death Wish'].Value then (definition.DeathWishDamage or definition.Damage) else definition.Damage
	local amount = if definition.Lethal then target.Config.Health.HealthValue.Value else Amount.Flat(flatDamage)
	Damage.Apply(target, amount, generation, definition.DeathDelay)
	if definition.StunDuration and Targeting.Valid(target, Towers) then
		StunLifetime.Apply(target.Config, definition.StunDuration)
	end
end

function Attack.new(enemy, definition)
	local Match = Match.ForEnemy(enemy)
	local rng = Random.new()
	local cleanup = function() end
	return {
		InitialCooldown = if definition.InitialMin then function() return rng:NextNumber(definition.InitialMin, definition.InitialMax) end else nil,
		Cooldown = function()
			local minimum = if definition.CooldownAttributes then enemy:GetAttribute('AttackMin') or definition.MinCooldown else definition.MinCooldown
			local maximum = if definition.CooldownAttributes then enemy:GetAttribute('AttackMax') or definition.MaxCooldown else definition.MaxCooldown
			return rng:NextNumber(math.max(0, minimum), math.max(0, minimum, maximum))
		end,
		Cancel = function() cleanup() end,
		Run = function(active)
			local target = Targeting.Find(enemy, Towers, (if definition.RangeAttribute then enemy:GetAttribute('Range') else nil) or definition.Range, definition.ExcludeCliff)
			if not target or not active() then return end
			local generation = Match.Capture()
			local stats = enemy:FindFirstChild('EnemyStats')
			local speed = stats and stats:FindFirstChild('Speed')
			local orig = stats and stats:FindFirstChild('OrigSpeed')
			local saved = speed and speed.Value
			local cleaned = false
			cleanup = function()
				if cleaned then return end
				cleaned = true
				if definition.Hold and enemy.Parent and speed and speed.Parent and speed.Value == 0 then
					speed.Value = if orig and orig.Parent then orig.Value else saved
				end
			end
			local ok, err = pcall(function()
				local impactDelay = math.max(0, definition.ImpactDelay or 0)
				local holdEnd = Match.Now() + (definition.Hold or 0)
				if impactDelay == 0 then dealDamage(target, definition, generation) end
				if definition.Hold then
					if speed then speed.Value = 0 end
					-- RotateMob uses the client's game clock, just like this hold.
					Mob.FacePart(enemy, target.PrimaryPart, definition.Hold)
				else
					local root = enemy:FindFirstChild('HumanoidRootPart')
					if root then
						local position = target.PrimaryPart.Position
						enemy.Hitbox.CFrame = CFrame.lookAt(root.Position, Vector3.new(position.X, root.Position.Y, position.Z))
					end
				end
				Rep.Events.AnimateEnemy:FireAllClients(enemy, definition.Animation or 'Fire', target)
				if impactDelay > 0 then
					if not Match.Wait(generation, impactDelay, active) then return end
					dealDamage(target, definition, generation)
				end
				if definition.SoundDelay and not Match.Wait(generation, definition.SoundDelay, active) then return end
				if definition.Sound and active() then
					local root = enemy:FindFirstChild('HumanoidRootPart')
					local sound = root and root:FindFirstChild(definition.Sound)
					if sound and sound:IsA('Sound') then sound:Play() end
				end
				if definition.Hold then Match.Wait(generation, math.max(0, holdEnd - Match.Now()), active) end
			end)
			cleanup()
			if not ok then error(err, 0) end
		end,
	}
end
return Attack
