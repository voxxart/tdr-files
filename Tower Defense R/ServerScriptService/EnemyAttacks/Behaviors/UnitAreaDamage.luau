-- Enemy AoE against friendly units. Called once at impact, with no persistent work.
local Damage = {}

function Damage.Apply(origin, radius, amount, includeBoundary)
	if type(amount) ~= 'number' or amount <= 0 or amount ~= amount or amount == math.huge then return end
	local units = workspace:FindFirstChild('Units')
	if not units then return end
	local radiusSquared = radius * radius
	for _, unit in units:GetChildren() do
		if not unit:IsA('Model') or unit:GetAttribute('Dead') then continue end
		local stats = unit:FindFirstChild('EnemyStats')
		local health = stats and stats:FindFirstChild('Health')
		local hitbox = unit:FindFirstChild('Hitbox')
		if not health or not (health:IsA('NumberValue') or health:IsA('IntValue')) or health.Value <= 0 then continue end
		if not hitbox or not hitbox:IsA('BasePart') then continue end
		-- Visible roots are positioned on clients; Hitbox is the server position.
		local delta = hitbox.Position - origin
		local distanceSquared = delta:Dot(delta)
		if distanceSquared < radiusSquared or (includeBoundary and distanceSquared == radiusSquared) then
			-- UnitSystem owns death effects, removal and counters on its next tick.
			health.Value = math.max(0, health.Value - amount)
		end
	end
end

return Damage
