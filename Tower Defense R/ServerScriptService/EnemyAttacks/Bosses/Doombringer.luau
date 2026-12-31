-- Server-authoritative, bounded FIFO casts. BossScope owns asynchronous work.
local Scope = require(script.Parent.Parent.BossScope)
local Match = require(game.ServerScriptService.Simulation.MatchService)
local StunLifetime = require(game.ServerScriptService.TowerSystem.StunLifetime)
local UnitAreaDamage = require(script.Parent.Parent.Behaviors.UnitAreaDamage)
local Rep = game:GetService('ReplicatedStorage')
local Players = game:GetService('Players')
local TweenService = game:GetService('TweenService')
local Settings = require(Rep.GameModules:WaitForChild('DoombringerSettings'))
local Mob = require(game.ServerScriptService.Main.Mob)

local Events = Rep:WaitForChild('Events')
local DoombringerEvents = Events:WaitForChild('DoombringerEvents')
local function remote(parent,name)
 local event=parent:FindFirstChild(name)
 if not event then event=Instance.new('RemoteEvent');event.Name=name;event.Parent=parent end
 assert(event:IsA('RemoteEvent'),name..' must be a RemoteEvent')
 return event
end
local Ability = remote(DoombringerEvents,'Ability')
local Lightning = remote(Events,'LightningImpactFX')

return function(boss)
local scope = Scope.new(boss)
local task = scope.Task
local Match = scope.Clock
local Info = workspace:WaitForChild('Info')
local GameSpeedValue = Info:WaitForChild('GameSpeed')
local Towers = workspace:WaitForChild('Towers')
local stats = boss:FindFirstChild('EnemyStats')
local health = stats and stats:FindFirstChild('Health')
local maximum = stats and stats:FindFirstChild('MaxHealth')
local speed = stats and stats:FindFirstChild('Speed')
local originalSpeed = stats and stats:FindFirstChild('OrigSpeed')
local generation = Match.Capture()
local now = Match.Now()
local state = {
 boss=boss, queue={}, queued={}, nextReady={}, readyAt=now,
 awarded={}, killedTowers=setmetatable({}, {__mode='k'}), tracks={},
 spawnHealth=health and health.Value or 1,
 lastPosition=boss:FindFirstChild('Hitbox') and boss.Hitbox.Position,
 cashTweenToken=0, castEffects={}, castSounds={},
}
local State = {[boss]=state} -- Existing optional cash-counter presentation.
for _,name in Settings.Order do state.nextReady[name]=now+Settings.Abilities[name].Cooldown end

local function getGameSpeed() return math.max(0, GameSpeedValue.Value) end
local function alive(model) return model and model.Parent and model:IsDescendantOf(workspace) end
local function ratio()
 local maxHP=maximum and maximum.Value or state.spawnHealth
 if not health or maxHP<=0 then return 1 end
 return math.clamp(health.Value/maxHP, 0, 1)
end
local function deathWish()
 local modifier=Info.Modifiers:FindFirstChild('Death Wish')
 return modifier and modifier.Value==true
end
local function getRewardAmount()
 local count=math.max(1, Info.PlrValue.Value)
 local amount=Settings.RewardPool
 if deathWish() then
  local folder=Info.Modifiers:FindFirstChild('DeathWishInfo')
  local eco=folder and folder:FindFirstChild('EcoDebuff')
  amount=math.round(amount*(eco and eco.Value or 1)-((count-1)*0.05))
 end
 return math.round(amount/count)
end
local function awardAll(amount)
 for _,player in Players:GetPlayers() do
  local cash=player:FindFirstChild('Cash')
  if cash then cash.Value+=amount end
 end
end
local function playCashTween(boss, amount)
	local head = boss:FindFirstChild("Head")
	local awardAtt = head and head:FindFirstChild("AwardMoneyAttachment")
	local cashCounterUI = awardAtt and awardAtt:FindFirstChild("CashCounter")
	local label = cashCounterUI and cashCounterUI:FindFirstChild("Cash")
	if not label or not cashCounterUI then return end

	local state = State[boss]
	if not state then return end

	state.cashTweenToken += 1
	local myToken = state.cashTweenToken

	if state.activePopTween then state.activePopTween:Cancel() end
	if state.activeFloatTween then state.activeFloatTween:Cancel() end
	state.activePopTween = nil
	state.activeFloatTween = nil

	cashCounterUI.Enabled = true
	label.Text = "+$" .. amount

	local originalPos = label.Position
	local originalSize = label.Size
	local originalAnchor = label.AnchorPoint

	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = originalPos
	label.Size = UDim2.new(
		originalSize.X.Scale * 0.8, originalSize.X.Offset * 0.8,
		originalSize.Y.Scale * 0.8, originalSize.Y.Offset * 0.8
	)

	state.activePopTween = scope:Own(TweenService:Create(label, TweenInfo.new(
		0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out
		), {
			Size = originalSize
		}))

	state.activeFloatTween = scope:Own(TweenService:Create(label, TweenInfo.new(
		0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out
		), {
			Position = UDim2.new(
				originalPos.X.Scale, originalPos.X.Offset,
				originalPos.Y.Scale, originalPos.Y.Offset - 18
			)
		}))

	scope:Play(state.activePopTween)

	scope:Once(state.activePopTween.Completed, function(playbackState)
		if not alive(boss) then return end
		if myToken ~= state.cashTweenToken then return end
		if playbackState == Enum.PlaybackState.Cancelled then return end
		scope:Play(state.activeFloatTween)
	end)

	scope:Once(state.activeFloatTween.Completed, function(playbackState)
		task.wait(1.2)
		if not alive(boss) then return end
		if myToken ~= state.cashTweenToken then return end
		if playbackState == Enum.PlaybackState.Cancelled then return end

		label.Position = originalPos
		label.Size = originalSize
		label.AnchorPoint = originalAnchor
		cashCounterUI.Enabled = false
	end)
end

local function valid(tower)
 if not tower or tower.Parent~=Towers or not tower:IsA('Model') or not tower.PrimaryPart
  or state.killedTowers[tower] or tower:GetAttribute('Dying') then return false end
 local config=tower:FindFirstChild('Config')
 local folder=config and config:FindFirstChild('Health')
 local hp=folder and folder:FindFirstChild('HealthValue')
 return hp~=nil and hp.Value>0 and folder:FindFirstChild('MaxHealth')~=nil
end
local function flying(tower)
 local flag=tower.Config:FindFirstChild('Flying')
 return flag~=nil and (not flag:IsA('BoolValue') or flag.Value==true)
end
local function nearest(range)
 local hitbox=boss:FindFirstChild('Hitbox')
 if not hitbox then return nil end
 local chosen,distance=nil,range
 for _,tower in Towers:GetChildren() do
  if valid(tower) and not flying(tower) then
   local d=(tower.PrimaryPart.Position-hitbox.Position).Magnitude
   if d<distance then chosen,distance=tower,d end
  end
 end
 return chosen
end
local function railTarget()
 local chosen,score=nil,-math.huge
 local fallback={}
 for _,tower in Towers:GetChildren() do
  if valid(tower) then
   table.insert(fallback,tower)
   if flying(tower) then
    local dps=tower.Config:FindFirstChild('DPS')
    local sell=tower.Config:FindFirstChild('SellValue')
    local value=(dps and dps.Value or 0)*(sell and sell.Value or 0)
    if value>score then chosen,score=tower,value end
   end
  end
 end
 return chosen or nearest(9999) or (#fallback>0 and fallback[math.random(#fallback)] or nil)
end
local function killTower(tower)
 if not valid(tower) then return end
 state.killedTowers[tower]=true
 local owner=tower.Config:FindFirstChild('Owner')
 local player=owner and Players:FindFirstChild(owner.Value)
 Events.AnimateTowerDeath:FireAllClients(tower,'TowerDeath',tower)
 scope:KillTower(tower,player)
end
local function damageTower(tower,amount)
 if not valid(tower) then return end
 local hp=tower.Config.Health.HealthValue
 hp.Value=math.max(0,hp.Value-amount)
 if hp.Value<=0 then
  -- valid() intentionally rejects zero-health towers; commit this death once.
  if not state.killedTowers[tower] then
   state.killedTowers[tower]=true
   local owner=tower.Config:FindFirstChild('Owner')
   Events.AnimateTowerDeath:FireAllClients(tower,'TowerDeath',tower)
   scope:KillTower(tower,owner and Players:FindFirstChild(owner.Value))
  end
 end
end
local function sound(name,restart)
 local root=boss:FindFirstChild('HumanoidRootPart')
 local effect=root and root:FindFirstChild(name)
 if effect and effect:IsA('Sound') then
  effect.PlaybackSpeed=math.max(getGameSpeed(),0.01)
  if restart then effect.TimePosition=0 end
  scope:Play(effect);state.castSounds[effect]=true
 end
end
local function claimHealthRewards()
 if state.cancelled or Match.Capture()~=generation then return end
 local current=ratio()
 local count=0
 for index,threshold in Settings.RewardRatios do
  if not state.awarded[index] and current<=threshold then state.awarded[index]=true;count+=1 end
 end
 if count>0 then
  local amount=getRewardAmount()*count
  awardAll(amount);playCashTween(boss,amount)
 end
 if not state.rewarded and current<=Settings.NearDefeatRatio then
  state.rewarded=true
  local hitbox=boss:FindFirstChild('Hitbox')
  local currency=Events:FindFirstChild('BPCurrency')
  local position=hitbox and hitbox.Position or state.lastPosition
  if position and currency then
   for _,player in Players:GetPlayers() do
    currency:FireClient(player,'ReleaseBPCurrency',0.3,8,position,player)
   end
  end
 end
end
local function enqueue(name,priority)
 if state.currentAbility==name then return end
 if state.queued[name] then
  if priority then
   local index=table.find(state.queue,name)
   if index then table.remove(state.queue,index);table.insert(state.queue,1,name) end
  end
  return
 end
 state.queued[name]=true
 if priority then table.insert(state.queue,1,name) else table.insert(state.queue,name) end
end
local function canCast(name)
 if name=='Slam' then return nearest(15)~=nil end
 if name=='Minigun' then return nearest(10)~=nil end
 if name=='Railgun' then return railTarget()~=nil end
 return true
end
local function collectDue()
 if not state.rageQueued and ratio()<=Settings.EnrageRatio then
  state.rageQueued=true;enqueue('Scream',true)
 end
 local due={}
 local current=Match.Now()
 for order,name in Settings.Order do
  if state.currentAbility~=name and not state.queued[name] and current>=state.nextReady[name] and canCast(name) then
   table.insert(due,{Name=name,Due=state.nextReady[name],Order=order})
  end
 end
 table.sort(due,function(a,b) return a.Due<b.Due or (a.Due==b.Due and a.Order<b.Order) end)
 for _,entry in due do enqueue(entry.Name) end
end
local function animatorForBoss()
 local controller=boss:FindFirstChild('AnimationController') or boss:FindFirstChildOfClass('Humanoid')
 if not controller then return nil end
 local animator=controller:FindFirstChildOfClass('Animator')
 if not animator then animator=Instance.new('Animator');animator.Parent=controller end
 return animator
end
local function trackFor(name)
 if state.tracks[name] then return state.tracks[name] end
 local animations=boss:FindFirstChild('Animations')
 local animation=animations and animations:FindFirstChild(Settings.Abilities[name].Animation)
 local animator=animatorForBoss()
 if not animation or not animator then
  warn('[Doombringer] Missing animation for '..name);return nil
 end
 local ok,track=pcall(animator.LoadAnimation,animator,animation)
 if not ok then warn('[Doombringer] '..tostring(track));return nil end
 track=scope:Own(track);track.Looped=false;track.Priority=Enum.AnimationPriority.Action4
 state.tracks[name]=track
 return track
end
local function syncAnimation()
 local track=state.track
 if not track then return end
 local cfg=Settings.Abilities[state.currentAbility]
 local factor=track.Length>0 and track.Length/cfg.Duration or 1
 if track.Length>0 and state.animationLength~=track.Length then
  state.animationLength=track.Length
  track.TimePosition=math.clamp((Match.Now()-state.startedAt)*factor,0,track.Length)
 end
 track:AdjustSpeed(if boss:GetAttribute('Frozen') then 0 else getGameSpeed()*factor)
end
local function waitUntil(offset)
 local remaining=state.startedAt+offset-Match.Now()
 if remaining>0 then task.wait(remaining) end
end
local function impact(name,target)
 local position=target and target.PrimaryPart and target.PrimaryPart.Position
 Ability:FireAllClients('Impact',boss,name,position)
end
local function endVisuals(name)
 if state.track then pcall(state.track.Stop,state.track,0.05);state.track=nil end
 for effect,previous in state.castEffects do if effect.Parent then effect.Enabled=previous end end
 table.clear(state.castEffects)
 for effect in state.castSounds do if effect.Parent and effect.Looped then effect:Stop() end end
 table.clear(state.castSounds)
 if boss.Parent then
  boss:SetAttribute('DoombringerAbilityActive',false)
  boss:SetAttribute('DoombringerCurrentAbility',nil)
 end
 Ability:FireAllClients('End',boss,name)
end
local function missileMuzzle()
 local missiles=boss:FindFirstChild('Missiles')
 local cannon=missiles and missiles:FindFirstChild('Cannon')
 local start=cannon and cannon:FindFirstChild('Start')
 if start and start:IsA('Attachment') then return start.WorldCFrame end
 if start and start:IsA('BasePart') then return start.CFrame end
end
local function missileImpact(id,position)
 local cfg=Settings.Missiles
 Ability:FireAllClients('MissileImpact',boss,'Scream',{Id=id,Position=position,Radius=cfg.Radius})
 for _,tower in Towers:GetChildren() do
  if valid(tower) and (tower.PrimaryPart.Position-position).Magnitude<=cfg.Radius then
   damageTower(tower,cfg.Damage)
   if valid(tower) then StunLifetime.Apply(tower.Config,cfg.StunDuration) end
  end
 end
end
local function rageMissiles(cfg,fallback)
 if not missileMuzzle() then warn('[Doombringer] Missing Missiles.Cannon.Start');return end
 local targets={}
 for _,tower in Towers:GetChildren() do if valid(tower) then table.insert(targets,tower) end end
 local missiles=Settings.Missiles
 for index=1,missiles.Count do
  waitUntil(cfg.ImpactAt+(index-1)*missiles.LaunchSpacing)
  local muzzle=missileMuzzle()
  if not muzzle then break end
  for i=#targets,1,-1 do if not valid(targets[i]) then table.remove(targets,i) end end
  local target=#targets>0 and targets[math.random(#targets)]
  local hitbox=boss:FindFirstChild('Hitbox')
  local position=target and target.PrimaryPart.Position
   or (#fallback>0 and fallback[math.random(#fallback)]) or (hitbox and hitbox.Position or muzzle.Position)
  local duration=missiles.FlightMin+math.random()*(missiles.FlightMax-missiles.FlightMin)
  state.missileId=(state.missileId or 0)+1
  local id=state.missileId
  local data={Id=id,From=muzzle.Position,To=position,Duration=duration,
   Height=missiles.HeightMin+math.random()*(missiles.HeightMax-missiles.HeightMin),
   Side=Vector3.new(math.random(-12,12),0,math.random(-12,12)),
   Phase=math.random()*math.pi*2,Turns=1.2+math.random(),Curl=missiles.Curl}
  sound('Rocket',true)
  Ability:FireAllClients('MissileLaunch',boss,'Scream',data)
  state.rageMissilesEnd=math.max(state.rageMissilesEnd or 0,Match.Now()+duration)
  task.delay(duration,function() missileImpact(id,position) end)
 end
end
local handlers={}
handlers.Railgun=function(cfg,target)
 waitUntil(cfg.ImpactAt)
 sound('Railgun');impact('Railgun',target)
 if valid(target) then killTower(target) end
end
handlers.Slam=function(cfg,target)
 waitUntil(cfg.ImpactAt)
 sound('Slam');impact('Slam',target)
 if valid(target) then killTower(target) end
end
handlers.Stomp=function(cfg)
 waitUntil(cfg.ImpactAt)
 sound('Stomp');impact('Stomp')
 local hitbox=boss:FindFirstChild('Hitbox')
 if not hitbox then return end
 Events.Stomp:FireAllClients(hitbox.Position-Vector3.new(0,0.5,0),250)
 UnitAreaDamage.Apply(hitbox.Position,250,cfg.UnitDamage)
 for _,tower in Towers:GetChildren() do
  if valid(tower) and not flying(tower) and (tower.PrimaryPart.Position-hitbox.Position).Magnitude<250 then
   damageTower(tower,10)
   if valid(tower) and (not tower.Config:FindFirstChild('CliffTower') or tower.Config:FindFirstChild('Stunned')) then
    StunLifetime.Apply(tower.Config,5)
   end
  end
 end
end
handlers.Minigun=function(cfg,target)
 waitUntil(cfg.ImpactAt)
 impact('Minigun',target)
 local targets={}
 if valid(target) then
  table.insert(targets,target)
  local root=boss:FindFirstChild('HumanoidRootPart')
  if root then
   local delta=target.PrimaryPart.Position-root.Position
   if delta.Magnitude>0 then
    local direction=delta.Unit
    for _,other in Towers:GetChildren() do
     if other~=target and valid(other) and (other.PrimaryPart.Position-target.PrimaryPart.Position).Magnitude<=5 then
      local toOther=other.PrimaryPart.Position-root.Position
      if toOther.Magnitude>0 and direction:Dot(toOther.Unit)>=math.cos(math.rad(20)) then table.insert(targets,other) end
     end
    end
   end
  end
 end
 local initial=deathWish() and 3.13 or 2.5
 for _,tower in targets do damageTower(tower,initial) end
 -- Preserve the old 10 x 5 damage ticks, now entirely inside the firing window.
 for tick=1,cfg.Ticks do
  waitUntil(cfg.ImpactAt+(cfg.ChannelEnd-cfg.ImpactAt)*tick/cfg.Ticks)
  for _,tower in targets do damageTower(tower,5) end
 end
 Ability:FireAllClients('ChannelEnd',boss,'Minigun')
end
handlers.Scream=function(cfg)
 local candidates={}
 for _,tower in Towers:GetChildren() do if valid(tower) then table.insert(candidates,tower) end end
 for index=#candidates,2,-1 do
  local other=math.random(index);candidates[index],candidates[other]=candidates[other],candidates[index]
 end
 local count=math.min(#candidates,math.max(1,math.floor(#candidates*(deathWish() and 0.33 or 0.25))))
 local positions={}
 for index=1,count do table.insert(positions,candidates[index].PrimaryPart.Position) end
 -- Start the shared bolt's .15-second build before the animation impact.
 waitUntil(math.max(0,cfg.ImpactAt-Settings.LightningBuildTime))
 if #positions>0 then Lightning:FireAllClients('DoombringerStrikes',positions) end
 waitUntil(cfg.ImpactAt)
 state.enraged=true;sound('Scream');impact('Scream')
 if originalSpeed then originalSpeed.Value*=1.3 end
 local torso=boss:FindFirstChild('Torso')
 if torso then
  for _,name in {'SPECKS','SPIKES'} do
   local effect=torso:FindFirstChild(name)
   if effect then state.castEffects[effect]=effect.Enabled;scope:Set(effect,'Enabled',true) end
  end
 end
 for index=1,count do killTower(candidates[index]) end
 for _,tower in Towers:GetChildren() do
  if valid(tower) then StunLifetime.Apply(tower.Config,Settings.RageStunDuration) end
 end
 rageMissiles(cfg,positions)
 enqueue('Summon',true) -- Rage's follow-up precedes any regular ability already waiting.
end
handlers.Summon=function(cfg)
 waitUntil(cfg.ImpactAt)
 sound('Scream');impact('Summon')
 Events.SummonEnemy:Fire(boss,function() return scope:Active() end)
end
local function execute(name)
 if state.currentAbility or not scope:Active() then return end
 local cfg=Settings.Abilities[name]
 local target=name=='Railgun' and railTarget() or (name=='Slam' and nearest(15) or (name=='Minigun' and nearest(10) or nil))
 state.currentAbility=name;state.startedAt=Match.Now();state.animationLength=nil
 state.previousSpeed=speed and speed.Value
 if cfg.Freeze and speed then scope:Set(speed,'Value',0) end
 boss:SetAttribute('DoombringerAbilityActive',true)
 boss:SetAttribute('DoombringerCurrentAbility',name)
 Ability:FireAllClients('Start',boss,name)
 if cfg.Face and valid(target) then Mob.FacePart(boss,target.PrimaryPart,cfg.Duration) end
 task.spawn(function()
  local ok,err=xpcall(function()
   state.track=trackFor(name)
   if state.track then state.track:Play(0.05,1,1);syncAnimation() end
   handlers[name](cfg,target)
   waitUntil(cfg.Duration)
  end,debug.traceback)
  endVisuals(name)
  if cfg.Freeze and speed and speed.Parent then speed.Value=originalSpeed and originalSpeed.Value or state.previousSpeed end
  state.currentAbility=nil
  if cfg.Cooldown then state.nextReady[name]=Match.Now()+cfg.Cooldown end
  state.readyAt=Match.Now()+Settings.Recovery
  if name=='Scream' then state.readyAt=math.max(state.readyAt,state.rageMissilesEnd or 0) end
  if not ok and scope:Active() then warn('[Doombringer '..name..'] '..tostring(err)) end
 end)
end
local function cancel()
 if state.cancelled then return end
 -- A fatal hit can remove the boss before the next manager pass.
 if health and health.Value<=0 and state.attached then claimHealthRewards() end
 state.cancelled=true
 Ability:FireAllClients('MissileClear',boss)
 endVisuals(state.currentAbility)
 scope:Cancel()
 if speed and speed.Parent and originalSpeed then speed.Value=originalSpeed.Value end
 state.currentAbility=nil;table.clear(state.queue);table.clear(state.queued)
 State[boss]=nil
end
return {
 InitialCooldown=function() return 0 end,
 Cooldown=function() return 0.1 end,
 Attach=function()
  state.attached=true
  animatorForBoss() -- Create the replicated Animator before clients cache locomotion.
  if health then scope:Own(health:GetPropertyChangedSignal('Value'):Connect(claimHealthRewards)) end
  scope:Own(GameSpeedValue:GetPropertyChangedSignal('Value'):Connect(syncAnimation))
 end,
 Run=function(active)
  if not active() or not scope:Active() then return end
  local hitbox=boss:FindFirstChild('Hitbox')
  if hitbox then state.lastPosition=hitbox.Position end
  scope:Sweep();claimHealthRewards();collectDue();syncAnimation()
  if state.currentAbility or Match.Now()<state.readyAt then return end
  for _=1,#state.queue do
   local name=table.remove(state.queue,1);state.queued[name]=nil
   if canCast(name) then execute(name);break end
  end
 end,
 Cancel=cancel,
}
end
