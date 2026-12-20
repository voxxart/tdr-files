local Collection = game:GetService('CollectionService')
local Attacks = require(script.Parent.AttackService)
local Direct = require(script.Parent.Behaviors.DirectTowerAttack)
local Rewards = require(script.Parent.Behaviors.MarauderRewards)

local definition = {
	Range = 8, RangeAttribute = true,
	MinCooldown = 10, MaxCooldown = 11,
	Damage = 300, StunDuration = 5, ImpactDelay = 2, Hold = 4.15, DeathDelay = 0,
	Animation = 'Attack', Sound = 'Attack',
}

local function start(enemy)
	if not enemy:IsDescendantOf(workspace) then return end
	local behavior = Direct.new(enemy, definition)
	local detach
	local cancel = behavior.Cancel
	behavior.Attach = function() detach = Rewards.Attach(enemy) end
	behavior.Cancel = function() cancel(); if detach then detach(); detach = nil end end
	Attacks.Add(enemy, behavior)
end
for _, enemy in Collection:GetTagged('Marauder') do start(enemy) end
Collection:GetInstanceAddedSignal('Marauder'):Connect(start)
Collection:GetInstanceRemovedSignal('Marauder'):Connect(Attacks.Remove)
