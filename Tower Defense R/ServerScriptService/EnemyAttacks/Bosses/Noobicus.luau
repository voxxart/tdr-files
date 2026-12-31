-- Boss ability logic is isolated per entity; BossScope owns all delayed work.
local Scope = require(script.Parent.Parent.BossScope)
local Match = require(game.ServerScriptService.Simulation.MatchService)
local StunLifetime = require(game.ServerScriptService.TowerSystem.StunLifetime)
local Settings = require(script.Parent.NoobicusSettings)
local UnitAreaDamage = require(script.Parent.Parent.Behaviors.UnitAreaDamage)
return function(enemy)
local scope = Scope.new(enemy)
local task = scope.Task
local Match = scope.Clock
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TowersFolder = workspace:WaitForChild("Towers")
local Info = workspace:WaitForChild("Info")
local GameSpeedValue = Info:WaitForChild("GameSpeed")

local Events = ReplicatedStorage:WaitForChild("Events")

-- Noobicus Events
local NoobEvents = Events:WaitForChild("NoobicusEvents")
local AirStrikeEvent = NoobEvents:WaitForChild("AirStrike"):WaitForChild("AirStrikeClient")
local ShieldEvent = NoobEvents:WaitForChild("Shield"):WaitForChild("ShieldClient")

local ShockWaveEvent = Events:WaitForChild("Stomp")
local SummonEnemyEvent = Events:WaitForChild("SummonEnemy")

local State = setmetatable({}, { __mode = "k" })

-- Tracks towers currently being killed to prevent double-processing
local killingInProgress = {}

-- CONFIG
local COOLDOWNS = {}
for name,cfg in Settings.Abilities do COOLDOWNS[name]=cfg.Cooldown end
local animationTracks={}

local STOMP_RADIUS = 250
local STOMP_DURATION = 2
local AIRSTRIKE_SPLASH_RADIUS = 5
local AIRSTRIKE_STUN_DURATION = 5
local Extra_Threshold = 250

-- Helpers
local function getGameSpeed()
	local v = GameSpeedValue.Value
	return v > 0 and v or 1
end

local function getBossStats(boss)
	return boss:FindFirstChild("EnemyStats")
end

local function getBossHealth(boss)
	local stats = getBossStats(boss)
	local hp = stats and stats:FindFirstChild("Health")
	return hp and hp.Value
end

local function getRandomTower()
	local towers = TowersFolder:GetChildren()
	if #towers == 0 then return nil end
	return towers[math.random(1, #towers)]
end

local function resolveOwner(tower)
	local config = tower:FindFirstChild("Config")
	if not config then return nil end
	local ownerValue = config:FindFirstChild("Owner")
	if not ownerValue then return nil end
	return Players:FindFirstChild(ownerValue.Value)
end

-- Applies damage to a tower, returns true if it died
local function damageTower(tower, amount)
	local config = tower:FindFirstChild("Config")
	if not config then
		warn("[AirStrike] damageTower: no Config on", tower)
		return false
	end
	local health = config:FindFirstChild("Health")
	if not health then
		warn("[AirStrike] damageTower: no Health folder on", tower)
		return false
	end
	local healthValue = health:FindFirstChild("HealthValue")
	if not healthValue then
		warn("[AirStrike] damageTower: no HealthValue on", tower, "| Health children:", health:GetChildren())
		return false
	end
	local damage = amount
	local before = healthValue.Value
	healthValue.Value = math.max(0, healthValue.Value - damage)
	local died = healthValue.Value <= 0

	return died
end

-- Kills a single tower safely
local function killTower(tower)
	if killingInProgress[tower] then return end
	if not tower or not tower.Parent then return end

	killingInProgress[tower] = true

	ReplicatedStorage.Events.AnimateTowerDeath:FireAllClients(tower, "TowerDeath")

	local owner = resolveOwner(tower)
	scope:KillTower(tower, owner)

	-- KillTower does task.wait internally before calling Sell.
	-- If Sell fails (no owner, player left, etc.) the tower stays in workspace.
	-- Wait slightly longer than KillTower's internal delay, then force-destroy.
	local GameSpeedValue = workspace.Info:FindFirstChild("GameSpeed")
	local gs = GameSpeedValue and GameSpeedValue.Value or 1
	if gs <= 0 then gs = 1 end

	task.delay(3, function()
		if tower and tower.Parent then
			warn("[AirStrike] Tower not removed by Sell — force destroying:", tower.Name)
			scope:Destroy(tower)
		end
		killingInProgress[tower] = nil
	end)
end

-- FIFO casts: collect due abilities even while another ability is active.
local function enqueueDue(state,now)
 local due={}
 for index,name in Settings.Order do
  if state.currentAbility~=name and not state.queued[name] and now>=state.nextReady[name] then
   table.insert(due,{Name=name,Due=state.nextReady[name],Order=index})
  end
 end
 table.sort(due,function(a,b) return a.Due<b.Due or (a.Due==b.Due and a.Order<b.Order) end)
 for _,entry in due do
  state.queued[entry.Name]=true
  table.insert(state.queue,entry.Name)
 end
end
local function popNext(state,now)
 if state.currentAbility or now<state.readyAt then return nil end
 local name=table.remove(state.queue,1)
 if name then state.queued[name]=nil end
 return name
end
local function abilityTrack(name)
 if animationTracks[name] then return animationTracks[name] end
 local animations=enemy:FindFirstChild('Animations')
 local cfg=Settings.Abilities[name]
 local animation=animations and (animations:FindFirstChild(cfg.Animation)
  or (cfg.Fallback and animations:FindFirstChild(cfg.Fallback)))
 local controller=enemy:FindFirstChild('AnimationController') or enemy:FindFirstChildOfClass('Humanoid')
 if not animation or not controller then return nil end
 local animator=controller:FindFirstChildOfClass('Animator')
 if not animator then animator=Instance.new('Animator');animator.Parent=controller end
 local ok,track=pcall(animator.LoadAnimation,animator,animation)
 if not ok then warn('[GenNoob animation] '..name..': '..tostring(track));return nil end
 track=scope:Own(track)
 track.Looped=false;track.Priority=Enum.AnimationPriority.Action4
 animationTracks[name]=track
 return track
end
local function updateAbilitySpeed(state)
 local track=state.abilityTrack
 if track then
  local factor=if track.Length>0 then track.Length/state.abilityDuration else 1
  if track.Length>0 and state.animationLength~=track.Length then
   state.animationLength=track.Length
   track.TimePosition=math.clamp((Match.Now()-state.abilityStartedAt)*factor,0,track.Length)
  end
  track:AdjustSpeed(if enemy:GetAttribute('Frozen') then 0 else getGameSpeed()*factor)
 end
end
local function waitAbilityPoint(state,point)
 local cfg=Settings.Abilities[state.currentAbility]
 local offset=math.clamp(cfg[point] or 0,0,state.abilityDuration)
 local remaining=state.abilityStartedAt+offset-Match.Now()
 if remaining>0 then task.wait(remaining) end
end
local function endAbility(state,name)
 if state.currentAbility~=name then return end
 state.currentAbility=nil
 state.nextReady[name]=Match.Now()+COOLDOWNS[name]
 state.readyAt=Match.Now()+Settings.Recovery
end
local function runAbility(enemy,state,name,duration,freeze,fn)
 if state.currentAbility or not scope:Active() then return false end
 state.currentAbility=name
 state.abilityDuration=math.max(0.05,Settings.Abilities[name].Duration or duration)
 state.abilityStartedAt=Match.Now()
 state.animationLength=nil
 enemy:SetAttribute('NoobicusAbilityActive',true)
 enemy:SetAttribute('NoobicusCurrentAbility',name)
 task.spawn(function()
  local stats=enemy:FindFirstChild('EnemyStats')
  local speed=stats and stats:FindFirstChild('Speed')
  local previousSpeed=speed and speed.Value
  local ok,err=xpcall(function()
   if freeze and speed then scope:Set(speed,'Value',0) end
   state.abilityTrack=abilityTrack(name)
   if state.abilityTrack then
    state.abilityTrack:Play(0.1,1,1)
    updateAbilitySpeed(state)
   end
   fn()
   local remaining=state.abilityStartedAt+state.abilityDuration-Match.Now()
   if remaining>0 then task.wait(remaining) end
  end,debug.traceback)
  -- Release temporary leases even when a visual, sound, or target fails.
  for _,resource in state.castResources do scope:Destroy(resource) end
  table.clear(state.castResources)
  if state.abilityTrack then state.abilityTrack:Stop(0.1);state.abilityTrack=nil end
  if freeze and speed and speed.Parent then
   local original=stats:FindFirstChild('OrigSpeed')
   speed.Value=if original then original.Value else previousSpeed
  end
  if enemy.Parent then
   enemy:SetAttribute('NoobicusAbilityActive',false)
   enemy:SetAttribute('NoobicusCurrentAbility',nil)
  end
  if not ok and scope:Active() then warn('[GenNoob '..name..' Error]: '..tostring(err)) end
  endAbility(state,name)
 end)
 return true
end

-- ABILITIES

-- ✈️ AirStrike — damage handled SERVER-SIDE, client only does visuals
local function doAirStrike(enemy, state)
	runAbility(enemy, state, "AirStrike", 5, true, function()
		local target = getRandomTower()
		if not target then warn("[AirStrike] No towers to target") return end
		if not target.PrimaryPart then warn("[AirStrike] Target missing PrimaryPart") return end
		if killingInProgress[target] then warn("[AirStrike] Target already dying") return end

		-- SellLock stops the player manually selling during the animation.
		-- We keep a reference so we can destroy it BEFORE damage is applied,
		-- because Sell() checks for SellLock and silently returns if it exists.
		local config = target:FindFirstChild("Config")
		local sellLock = nil
		if config then
			sellLock = scope:Own(Instance.new("BoolValue"))
			sellLock.Name = "SellLock"
			sellLock.Parent = config
			table.insert(state.castResources,sellLock)
		end

		-- Play animation and notify clients for visuals only

		local talk = enemy:FindFirstChild("HumanoidRootPart") and enemy.HumanoidRootPart:FindFirstChild("Talking")
		if talk then scope:Play(talk) end

		AirStrikeEvent:FireAllClients(enemy, target, Settings.Abilities.AirStrike.ImpactAt)

		-- Wait for the animation/visual delay before applying damage
		waitAbilityPoint(state,"ImpactAt")

		-- ⚠️ Remove SellLock BEFORE damage so Sell() won't be blocked
		if sellLock and sellLock.Parent then
			scope:Destroy(sellLock)
			sellLock = nil
		end

		-- Re-validate target still exists after wait
		if not target or not target.Parent then
			warn("[AirStrike] Target gone after wait")
			return
		end

		local primaryPos = target.PrimaryPart and target.PrimaryPart.Position
		if not primaryPos then
			warn("[AirStrike] Target lost PrimaryPart after wait")
			return
		end

		local towersToKill = {}

		-- Damage primary target
		local isFlying = config and config:FindFirstChild("Flying") ~= nil
		local primaryDamage = isFlying and 77 or 90
		if damageTower(target, primaryDamage) then
			table.insert(towersToKill, target)
		elseif config then
			StunLifetime.Apply(config, AIRSTRIKE_STUN_DURATION)
		end

		-- Splash damage to nearby towers
		for _, otherTower in ipairs(TowersFolder:GetChildren()) do
			if  otherTower ~= target
				and otherTower.Parent
				and not killingInProgress[otherTower]
				and otherTower:FindFirstChild("Config")
				and otherTower.Config:FindFirstChild("Health")
				and otherTower.Config.Health:FindFirstChild("HealthValue")
				and otherTower.PrimaryPart
			then
				local dist = (otherTower.PrimaryPart.Position - primaryPos).Magnitude
				if dist <= AIRSTRIKE_SPLASH_RADIUS then
					local otherFlying = otherTower.Config:FindFirstChild("Flying") ~= nil
					local splashDamage = otherFlying and 8 or 30
					if damageTower(otherTower, splashDamage) then
						table.insert(towersToKill, otherTower)
					else
						StunLifetime.Apply(otherTower.Config, AIRSTRIKE_STUN_DURATION)
					end
				end
			end
		end

		-- Kill all towers that died
		for _, tower in ipairs(towersToKill) do
			killTower(tower)
		end
	end)
end

-- 🛡 Shield
local function doShield(enemy, state)
	runAbility(enemy, state, "Shield", 6, false, function()
		waitAbilityPoint(state,"ImpactAt")
		local hrp = enemy:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:FindFirstChild("ShieldOn") then
			scope:Play(hrp.ShieldOn)
		end

		ShieldEvent:FireAllClients(enemy, math.max(0,state.abilityDuration-(Match.Now()-state.abilityStartedAt)))

		local stats = enemy:FindFirstChild("EnemyStats")
		if not stats then return end

		local inv = scope:Own(Instance.new("BoolValue"))
		inv.Name = "Invincible"
		inv.Parent = stats
		table.insert(state.castResources,inv)

		task.wait(math.max(0,state.abilityStartedAt+state.abilityDuration-Match.Now()))

		if inv and inv.Parent then scope:Destroy(inv) end
	end)
end

-- 💥 Stomp
local function doStomp(enemy, state)
	runAbility(enemy, state, "Stomp", STOMP_DURATION, true, function()
		waitAbilityPoint(state,"ImpactAt")

		local hitbox = enemy:FindFirstChild("Hitbox")
		if not hitbox then return end

		local hrp=enemy:FindFirstChild("HumanoidRootPart")
		local sound=hrp and hrp:FindFirstChild("Stomp")
		if sound then scope:Play(sound) end
		ShockWaveEvent:FireAllClients(hitbox.Position, STOMP_RADIUS)
		UnitAreaDamage.Apply(hitbox.Position, STOMP_RADIUS, Settings.Abilities.Stomp.UnitDamage)

		local towersToKill = {}

		for _, tower in ipairs(TowersFolder:GetChildren()) do
			local config = tower:FindFirstChild("Config")
			local hrp = tower:FindFirstChild("HumanoidRootPart") or tower.PrimaryPart

			if config and hrp and not (config:FindFirstChild("Flying") and config.Flying.Value) then
				local dist = (hitbox.Position - hrp.Position).Magnitude
				if dist < STOMP_RADIUS then
					local died = damageTower(tower, 10)
					-- Stun regardless of death
					StunLifetime.Apply(config, 3)
					if died then
						table.insert(towersToKill, tower)
					end
				end
			end
		end

		for _, tower in ipairs(towersToKill) do
			killTower(tower)
		end

	end)
end

local function tryReward(boss, state)
	if state.rewarded then return end

	local hp = getBossHealth(boss)
	if not hp or hp > Extra_Threshold then return end

	state.rewarded = true

	for _, plr in ipairs(Players:GetPlayers()) do
		ReplicatedStorage.Events.BPCurrency:FireClient(
			plr,
			"ReleaseBPCurrency",
			0.3,
			8,
			boss.Hitbox.Position,
			plr
		)
	end
end

-- 👹 Summon
local function doSummon(enemy, state)
	runAbility(enemy, state, "Summon", 1.5, true, function()

		waitAbilityPoint(state,"ImpactAt")
		local hrp = enemy:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:FindFirstChild("Death") then
			scope:Play(hrp.Death)
		end

		SummonEnemyEvent:Fire(enemy, function() return scope:Active() end)
	end)
end

-- INIT
local function initEnemy(enemy)
	if State[enemy] then return end

	local now = Match.Now()
	local nextReady={}
	for name,cfg in Settings.Abilities do nextReady[name]=now+(cfg.InitialDelay or cfg.Cooldown) end
	State[enemy]={enemy=enemy,currentAbility=nil,rewarded=false,
	 queue={},queued={},nextReady=nextReady,readyAt=now,castResources={}}

end

initEnemy(enemy)
-- Warm the handful of cached tracks before the first cast, avoiding first-use loads.
for _,name in Settings.Order do abilityTrack(name) end
return {
	Cooldown = function() return 0.1 end,
	InitialCooldown = function() return 0 end,
	Run = function(active)
		if not active() or not scope:Active() then return end
		scope:Sweep()
		local state = State[enemy]
		if not state then return end
		local now = Match.Now()
		tryReward(enemy, state)
		enqueueDue(state,now)
		if state.currentAbility then updateAbilitySpeed(state);return end
		local name=popNext(state,now)
		if name=='Shield' then doShield(enemy,state)
		elseif name=='Stomp' then doStomp(enemy,state)
		elseif name=='AirStrike' then doAirStrike(enemy,state)
		elseif name=='Summon' then doSummon(enemy,state) end
	end,
	Cancel = function()
		scope:Cancel()
		local state = State[enemy]
		if state then
			table.clear(state.queue);table.clear(state.queued)
			if enemy.Parent then enemy:SetAttribute('NoobicusAbilityActive',false);enemy:SetAttribute('NoobicusCurrentAbility',nil) end
			if state.activePopTween then state.activePopTween:Cancel() end
			if state.activeFloatTween then state.activeFloatTween:Cancel() end
		end
		State[enemy] = nil
	end,
}
end
