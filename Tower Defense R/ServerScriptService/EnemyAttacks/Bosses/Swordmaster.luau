-- One bounded FIFO per boss. Impacts use the match clock; BossScope owns all casts.
local Scope = require(script.Parent.Parent.BossScope)
local Match = require(game.ServerScriptService.Simulation.MatchService)
local Damage = require(script.Parent.Parent.Behaviors.TowerDamage)
local UnitDamage = require(script.Parent.Parent.Behaviors.UnitAreaDamage)
local Stun = require(game.ServerScriptService.TowerSystem.StunLifetime)
local Mob = require(game.ServerScriptService.Main.Mob)
local Rep = game:GetService('ReplicatedStorage')
local Players = game:GetService('Players')
local Settings = require(Rep.GameModules:WaitForChild('SwordmasterSettings'))
local Events = Rep:WaitForChild('Events')
local folder = Events:FindFirstChild('SwordMaster')
if not folder then folder=Instance.new('Folder');folder.Name='SwordMaster';folder.Parent=Events end
local Ability = folder:FindFirstChild('Ability')
if not Ability then Ability=Instance.new('RemoteEvent');Ability.Name='Ability';Ability.Parent=folder end
assert(Ability:IsA('RemoteEvent'), 'SwordMaster.Ability must be a RemoteEvent')

return function(boss)
	local scope = Scope.new(boss)
	local task = scope.Task
local Match = scope.Clock
	local generation = Match.Capture()
	local info = workspace:WaitForChild('Info')
	local towers = workspace:WaitForChild('Towers')
	local stats = boss:FindFirstChild('EnemyStats')
	local health = stats and stats:FindFirstChild('Health')
	local maximum = stats and stats:FindFirstChild('MaxHealth')
	local speed = stats and stats:FindFirstChild('Speed')
	local originalSpeed = stats and stats:FindFirstChild('OrigSpeed')
	local state = {Queue={}, Queued={}, Next={}, Tracks={}, Awarded={}, ReadyAt=Match.Now(),
		SpawnHealth=health and health.Value or 1, CastId=0, Sounds={}}
	if Settings.SpawnEMPDelay then state.OpeningEMPAt=Match.Now()+Settings.SpawnEMPDelay end
	for _, name in Settings.Order do state.Next[name]=Match.Now()+Settings.Abilities[name].Cooldown end

	local function valid(tower)
		if not tower or tower.Parent~=towers or not tower:IsA('Model') or not tower.PrimaryPart or tower:GetAttribute('Dying') then return false end
		local config=tower:FindFirstChild('Config')
		local hp=config and config:FindFirstChild('Health')
		local value=hp and hp:FindFirstChild('HealthValue')
		return value~=nil and value.Value>0 and hp:FindFirstChild('MaxHealth')~=nil
	end
	local function origin()
		local hitbox=boss:FindFirstChild('Hitbox')
		return hitbox and hitbox.Position
	end
	local function within(a,b,radius)
		local delta=a-b
		return delta.X*delta.X+delta.Z*delta.Z<=radius*radius
	end
	local function air(tower)
		for _, name in {'Flying','Aviator'} do
			local flag=tower.Config:FindFirstChild(name)
			if flag and flag:IsA('BoolValue') and flag.Value then return true end
		end
		return false
	end
	local function nearest(range,groundOnly)
		local position=origin()
		if not position then return nil end
		local best, distance=nil,range*range
		for _, tower in towers:GetChildren() do
			if valid(tower) and (not groundOnly or not air(tower)) then
				local delta=tower.PrimaryPart.Position-position
				local squared=delta.X*delta.X+delta.Z*delta.Z
				if squared<=distance then best=tower;distance=squared end
			end
		end
		return best
	end
	local function hit(tower,amount,duration)
		if not Match.IsCurrent(generation) or not scope:Active() or not valid(tower) then return end
		Damage.Apply(tower,amount,generation)
		if duration and valid(tower) then Stun.Apply(tower.Config,duration) end
	end
	local function units(amount)
		local position=origin()
		if position and Match.IsCurrent(generation) and scope:Active() then UnitDamage.Apply(position,math.huge,amount,true) end
	end
	local function broadcast(action,data)
		Ability:FireAllClients(action,boss,state.Current,data,state.CastId)
	end
	local function waitUntil(offset)
		local remaining=state.StartedAt+offset-Match.Now()
		if remaining>0 then task.wait(remaining) end
	end
	local function sound(name)
		local root=boss:FindFirstChild('HumanoidRootPart')
		local effect=root and root:FindFirstChild(name)
		if effect and effect:IsA('Sound') then
			effect.PlaybackSpeed=math.max(info.GameSpeed.Value,0.01)
			scope:Play(effect);state.Sounds[effect]=true
		end
	end
	local function healthRatio()
		local maxHP=maximum and maximum.Value or state.SpawnHealth
		return health and maxHP>0 and math.clamp(health.Value/maxHP,0,1) or 1
	end
	local function rewards()
		if state.Cancelled or not Match.IsCurrent(generation) or not health then return end
		local crossed=0
		for index, threshold in Settings.RewardThresholds do
			if not state.Awarded[index] and health.Value<=threshold then state.Awarded[index]=true;crossed+=1 end
		end
		if crossed>0 then
			local count=math.max(1,info.PlrValue.Value)
			local pool=Settings.RewardPool
			local modifiers=info:FindFirstChild('Modifiers')
			local wish=modifiers and modifiers:FindFirstChild('Death Wish')
			local wishInfo=modifiers and modifiers:FindFirstChild('DeathWishInfo')
			local eco=wishInfo and wishInfo:FindFirstChild('EcoDebuff')
			if wish and wish.Value then pool=math.round(pool*(eco and eco.Value or 1)-((count-1)*0.05)) end
			local amount=math.round(pool/count)*crossed
			for _, player in Players:GetPlayers() do
				local cash=player:FindFirstChild('Cash')
				if cash then cash.Value+=amount end
			end
			broadcast('Cash',amount)
		end
		if not state.CurrencyAwarded and health.Value<=Settings.NearDefeatHealth then
			state.CurrencyAwarded=true
			local event=Events:FindFirstChild('BPCurrency')
			local position=origin() or state.LastPosition
			if event and position then
				for _, player in Players:GetPlayers() do event:FireClient(player,'ReleaseBPCurrency',0.3,8,position,player) end
			end
		end
	end
	local function enqueue(name,priority)
		if state.Queued[name] then
			if priority then
				local index=table.find(state.Queue,name)
				if index then table.remove(state.Queue,index);table.insert(state.Queue,1,name) end
			end
			return
		end
		state.Queued[name]=true
		if priority then table.insert(state.Queue,1,name) else table.insert(state.Queue,name) end
	end
	local function animator()
		local controller=boss:FindFirstChild('AnimationController') or boss:FindFirstChildOfClass('Humanoid')
		if not controller then return nil end
		local result=controller:FindFirstChildOfClass('Animator')
		if not result then result=Instance.new('Animator');result.Parent=controller end
		return result
	end
	local function trackFor(name)
		if state.Tracks[name] then return state.Tracks[name] end
		local cfg=Settings.Abilities[name]
		local animations=boss:FindFirstChild('Animations')
		local animation=animations and animations:FindFirstChild(cfg.Animation)
		local controller=animator()
		if not animation or not controller then
			if not cfg.OptionalAnimation then
				state.MissingAnimations=state.MissingAnimations or {}
				if not state.MissingAnimations[name] then
					state.MissingAnimations[name]=true;warn('[Swordmaster] Missing animation: '..cfg.Animation)
				end
			end
			return nil
		end
		local ok,track=pcall(controller.LoadAnimation,controller,animation)
		if not ok then warn('[Swordmaster] '..tostring(track));return nil end
		track=scope:Own(track);track.Looped=false;track.Priority=Enum.AnimationPriority.Action4
		state.Tracks[name]=track
		return track
	end
	local function syncAnimation()
		local track=state.Track
		if not track then return end
		local cfg=Settings.Abilities[state.Current]
		local factor=track.Length>0 and track.Length/cfg.Duration or 1
		if track.Length>0 and state.AnimationLength~=track.Length then
			state.AnimationLength=track.Length
			track.TimePosition=math.clamp((Match.Now()-state.StartedAt)*factor,0,track.Length)
		end
		track:AdjustSpeed(if boss:GetAttribute('Frozen') then 0 else math.max(0,info.GameSpeed.Value)*factor)
	end
	local function ground(tower)
		local part=tower.PrimaryPart
		local humanoid=tower:FindFirstChildOfClass('Humanoid')
		local position=part.Position-Vector3.new(0,part.Size.Y*0.5+(humanoid and humanoid.HipHeight or 0),0)
		local map=workspace:FindFirstChild('Map')
		if map then
			local params=RaycastParams.new()
			params.FilterType=Enum.RaycastFilterType.Include;params.FilterDescendantsInstances={map}
			local result=workspace:Raycast(part.Position+Vector3.new(0,5,0),Vector3.new(0,-200,0),params)
			if result then position=result.Position end
		end
		return position
	end
	local handlers={}
	handlers.SwordThrow=function(cfg,target)
		waitUntil(cfg.ImpactAt)
		if not valid(target) then return end
		local position=ground(target)
		broadcast('SwordLaunch',{Id=1,To=position,Duration=cfg.FlightTime,ReturnAt=cfg.ReturnAt-cfg.ImpactAt})
		sound('SwordThrow')
		waitUntil(cfg.ImpactAt+cfg.FlightTime)
		broadcast('SwordImpact',{Id=1,Position=position,Radius=cfg.Radius})
		for _, tower in towers:GetChildren() do
			if tower==target then hit(tower,cfg.Damage,cfg.Stun)
			elseif valid(tower) and within(tower.PrimaryPart.Position,position,cfg.Radius) then hit(tower,cfg.SplashDamage) end
		end
	end
	handlers.SwordRain=function(cfg)
		local interval=(cfg.Duration-cfg.ImpactAt)/math.max(1,cfg.Count-1)
		local used={}
		local lastPosition=origin()
		for index=1,cfg.Count do
			waitUntil(math.max(0,cfg.ImpactAt-cfg.FlightTime)+(index-1)*interval)
			local candidates={}
			for _, tower in towers:GetChildren() do if valid(tower) and not used[tower] then table.insert(candidates,tower) end end
			if #candidates==0 then
				table.clear(used)
				for _, tower in towers:GetChildren() do if valid(tower) then table.insert(candidates,tower) end end
			end
			local target=#candidates>0 and candidates[math.random(#candidates)] or nil
			if target then used[target]=true end
			local position=target and ground(target) or lastPosition
			if not position then break end
			lastPosition=position
			broadcast('SwordLaunch',{Id=index,To=position,From=position+Vector3.new(0,cfg.Height,0),Duration=cfg.FlightTime})
			local function impact()
				broadcast('SwordImpact',{Id=index,Position=position,Radius=cfg.Radius})
				for _, tower in towers:GetChildren() do
					if valid(tower) and within(tower.PrimaryPart.Position,position,cfg.Radius) then hit(tower,cfg.Damage,cfg.Stun) end
				end
			end
			if index==cfg.Count then waitUntil(cfg.Duration);impact()
			else task.delay(cfg.FlightTime,impact) end
		end
	end
	handlers.FireBreathe=function(cfg,target)
		local position=origin()
		if not position or not valid(target) then return end
		local aim=target.PrimaryPart.Position-position
		local length=math.sqrt(aim.X*aim.X+aim.Z*aim.Z)
		local ax,az=0,-1
		if length>1e-6 then ax,az=aim.X/length,aim.Z/length end
		local cosine=math.cos(math.rad(cfg.Angle or 55)*.5)
		local rangeSquared=(cfg.Range or math.huge)^2
		local function inCone(tower)
			local point=tower.PrimaryPart.Position
			local dx,dz=point.X-position.X,point.Z-position.Z
			local distance=dx*dx+dz*dz
			return distance<=rangeSquared and (distance<1e-12 or dx*ax+dz*az+1e-8>=math.sqrt(distance)*cosine)
		end
		waitUntil(cfg.ImpactAt);broadcast('ChannelStart')
		local previous=cfg.ImpactAt
		local applied=0
		while previous<cfg.ChannelEnd-1e-8 do
			local nextTick=math.min(cfg.ChannelEnd,previous+cfg.Tick)
			waitUntil(nextTick)
			-- Quantize the accumulated budget, preserving fractional carry between ticks.
			local total=math.floor(cfg.DPS*(nextTick-cfg.ImpactAt))
			local amount=total-applied
			for _, tower in towers:GetChildren() do
				if valid(tower) and not air(tower) and amount>0 and inCone(tower) then hit(tower,amount) end
			end
			applied=total
			previous=nextTick
		end
		broadcast('ChannelEnd')
	end
	handlers.Scream=function(cfg)
		waitUntil(cfg.ImpactAt);broadcast('Impact');sound('Scream')
		local position=origin()
		if not position then return end
		for _, tower in towers:GetChildren() do
			if valid(tower) then hit(tower,within(tower.PrimaryPart.Position,position,cfg.Radius) and cfg.NearDamage or cfg.Damage) end
		end
		units(cfg.UnitDamage)
	end
	handlers.EMP=function(cfg)
		waitUntil(cfg.ImpactAt);broadcast('Impact');sound('EMP')
		for _, tower in towers:GetChildren() do
			if valid(tower) then
				local special=air(tower)
				hit(tower,special and cfg.AirDamage or cfg.Damage,special and cfg.AirStun or cfg.Stun)
			end
		end
		waitUntil(cfg.EffectsEnd);broadcast('ChannelEnd')
	end
	handlers.Summon=function(cfg)
		waitUntil(cfg.ImpactAt);broadcast('Impact');sound('Summon')
		local container=workspace:FindFirstChild('Map')
		local map=container and (container:FindFirstChildOfClass('Folder') or container)
		local hitbox=boss:FindFirstChild('Hitbox')
		if not map or not hitbox then return end
		local frame=hitbox.CFrame
		local path,length,positions=Mob.GetClosestWaypointPath(map,frame)
		if not path then return end
		local alpha=boss:FindFirstChild('Alpha')
		for _, entry in Settings.Summons do
			if not scope:Active() then return end
			Mob.Summon(entry.Name,entry.Count,0.15,entry.HealthMultiplier,entry.SpeedMultiplier,map,
				alpha and alpha.Value or 0,frame,path,length,positions,function() return scope:Active() end,Match)
		end
	end
	handlers.SwordSpin=function(cfg)
		waitUntil(cfg.ImpactAt);broadcast('Impact');sound('SwordSpin')
		local position=origin()
		if not position then return end
		for _, tower in towers:GetChildren() do
			if valid(tower) and not air(tower) and within(tower.PrimaryPart.Position,position,cfg.Radius) then hit(tower,cfg.Damage,cfg.Stun) end
		end
	end
	handlers.ShieldRegen=function(cfg)
		waitUntil(cfg.ImpactAt)
		local shield=stats and stats:FindFirstChild('ShieldHealth')
		local value=shield and (shield:FindFirstChild('Health') or shield)
		if value and (value:IsA('NumberValue') or value:IsA('IntValue')) then
			local limit=shield:FindFirstChild('MaxHealth')
			value.Value=math.min(limit and limit.Value or math.huge,math.max(0,value.Value)+cfg.Amount)
		end
		broadcast('Impact');sound('Regeneration')
	end
	handlers.Rage=function(cfg)
		waitUntil(cfg.ImpactAt);state.Enraged=true;broadcast('Impact');sound('Rage')
		if originalSpeed then originalSpeed.Value*=Settings.RageSpeedMultiplier end
		for _, tower in towers:GetChildren() do hit(tower,cfg.Damage) end
		units(cfg.UnitDamage)
		waitUntil(cfg.BeamStart);broadcast('ChannelStart')
		for _, tower in towers:GetChildren() do hit(tower,cfg.BeamDamage,cfg.Stun) end
		units(cfg.BeamDamage)
		waitUntil(cfg.BeamEnd);broadcast('ChannelEnd')
		-- Priority insert in reverse order: rage -> scream -> summon -> regular FIFO.
		enqueue('Summon',true);enqueue('Scream',true)
	end
	local function canCast(name)
		if name=='SwordThrow' then return nearest(Settings.Abilities[name].Range)~=nil end
		if name=='SwordSpin' then return nearest(Settings.Abilities[name].Radius,true)~=nil end
		if name=='FireBreathe' then return nearest(math.huge,true)~=nil end
		return true
	end
	local function finish()
		if state.Track then pcall(state.Track.Stop,state.Track,0.05);state.Track=nil end
		for effect in state.Sounds do if effect.Parent and effect.Looped then effect:Stop() end end
		table.clear(state.Sounds)
		if boss.Parent then
			boss:SetAttribute('SwordmasterAbilityActive',false);boss:SetAttribute('SwordmasterCurrentAbility',nil)
			boss:SetAttribute('SwordmasterAnimationActive',false)
		end
		broadcast('End')
		local cfg=state.Current and Settings.Abilities[state.Current]
		if cfg and cfg.Freeze and speed and speed.Parent then speed.Value=originalSpeed and originalSpeed.Value or state.PreviousSpeed end
	end
	local function execute(name)
		local cfg=Settings.Abilities[name]
		local target=cfg.Face and nearest(cfg.Range or math.huge,name=='FireBreathe') or nil
		state.Current=name;state.CastId+=1;state.StartedAt=Match.Now();state.AnimationLength=nil
		state.PreviousSpeed=speed and speed.Value
		if cfg.Freeze and speed then scope:Set(speed,'Value',0) end
		task.spawn(function()
			local ok,err=xpcall(function()
				state.Track=trackFor(name)
				-- Optional, moving casts without a track must preserve cached Walk.
				local blockWalk=cfg.Freeze==true or not cfg.OptionalAnimation or state.Track~=nil
				boss:SetAttribute('SwordmasterCurrentAbility',name)
				boss:SetAttribute('SwordmasterAnimationActive',blockWalk)
				boss:SetAttribute('SwordmasterAbilityActive',true)
				broadcast('Start',{BlockWalk=blockWalk})
				if cfg.Face and valid(target) then Mob.FacePart(boss,target.PrimaryPart,cfg.Duration) end
				if state.Track then state.Track:Play(0.05,1,1);syncAnimation() end
				handlers[name](cfg,target)
				waitUntil(cfg.Duration)
			end,debug.traceback)
			finish();state.Current=nil
			if cfg.Cooldown then state.Next[name]=Match.Now()+cfg.Cooldown end
			state.ReadyAt=Match.Now()+Settings.Recovery
			if not ok and scope:Active() then warn('[Swordmaster '..name..'] '..tostring(err)) end
		end)
	end
	local function cancel()
		if state.Cancelled then return end
		if state.Attached and health and health.Value<=0 then rewards() end
		state.Cancelled=true;finish();scope:Cancel()
		if speed and speed.Parent and originalSpeed then speed.Value=originalSpeed.Value end
		state.Current=nil;table.clear(state.Queue);table.clear(state.Queued)
	end
	return {
		InitialCooldown=function() return 0 end,
		Cooldown=function() return 0.1 end,
		Attach=function()
			state.Attached=true;animator()
			if health then scope:Own(health:GetPropertyChangedSignal('Value'):Connect(rewards)) end
			scope:Own(info.GameSpeed:GetPropertyChangedSignal('Value'):Connect(syncAnimation))
		end,
		Run=function(active)
			if not active() or not scope:Active() then return end
			state.LastPosition=origin() or state.LastPosition
			scope:Sweep();rewards();syncAnimation()
			-- The opening EMP is independent of its normal cooldown and owns the first cast.
			if state.OpeningEMPAt then
				if Match.Now()>=state.OpeningEMPAt then
					state.OpeningEMPAt=nil
					execute('EMP')
				end
				return
			end
			if not state.RageQueued and healthRatio()<=Settings.EnrageRatio then state.RageQueued=true;enqueue('Rage',true) end
			local due={}
			for order, name in Settings.Order do
				if state.Current~=name and not state.Queued[name] and Match.Now()>=state.Next[name] and canCast(name) then
					table.insert(due,{Name=name,At=state.Next[name],Order=order})
				end
			end
			table.sort(due,function(a,b) return a.At<b.At or (a.At==b.At and a.Order<b.Order) end)
			for _, entry in due do enqueue(entry.Name) end
			if state.Current or Match.Now()<state.ReadyAt then return end
			for _=1,#state.Queue do
				local name=table.remove(state.Queue,1);state.Queued[name]=nil
				if canCast(name) then execute(name);break end
			end
		end,
		Cancel=cancel,
	}
end
