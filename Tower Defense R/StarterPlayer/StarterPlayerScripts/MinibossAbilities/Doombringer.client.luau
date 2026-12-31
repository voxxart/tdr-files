-- Cosmetic gun/slam effects follow authoritative cast milestones.
local Rep = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local Settings = require(Rep.GameModules:WaitForChild('DoombringerSettings'))
local Remote = Rep:WaitForChild('Events'):WaitForChild('DoombringerEvents'):WaitForChild('Ability')
local Info = workspace:WaitForChild('Info')
local MissileVisuals = require(Rep.GameModules:WaitForChild('DoombringerMissileVisuals'))
local Missiles = MissileVisuals.new(workspace,workspace:WaitForChild('Visual'),Rep)
local Active = {}
local heartbeat

local function enabled(folder,value)
 if not folder or not folder.Parent then return end
 for _,name in {'Smoke','Spark','flash1'} do
  local effect=folder:FindFirstChild(name)
  if effect then effect.Enabled=value end
 end
end
local function startFolder(enemy,name)
 local model=enemy:FindFirstChild(name=='Minigun' and 'ArmMinigun' or 'Gun')
 local weapon=model and model:FindFirstChild(name=='Minigun' and 'Spin' or 'Handle')
 return weapon and weapon:FindFirstChild('Start')
end
local function stopSound(entry)
 local effect=entry.Sound
 if effect.Parent then
  effect:Stop();effect.Looped=entry.Looped;effect.PlaybackSpeed=entry.Speed
 end
end
local function stop(enemy)
 local state=Active[enemy]
 if not state then return end
 enabled(state.Folder,false)
 for _,entry in state.Sounds do stopSound(entry) end
 if state.Slam then state.Slam:Destroy() end
 Active[enemy]=nil
 if next(Active)==nil and not Missiles:HasWork() and heartbeat then heartbeat:Disconnect();heartbeat=nil end
end
local function play(state,name)
 local root=state.Enemy:FindFirstChild('HumanoidRootPart')
 local effect=root and root:FindFirstChild(name)
 if not effect or not effect:IsA('Sound') then return end
 local entry={Sound=effect,Looped=effect.Looped,Speed=effect.PlaybackSpeed}
 state.Sounds[name]=entry
 effect.Looped=true;effect.PlaybackSpeed=math.max(Info.GameSpeed.Value,0.01);effect:Play()
end
local function stopChannel(state)
 enabled(state.Folder,false)
 for name,entry in state.Sounds do stopSound(entry);state.Sounds[name]=nil end
end
local function step(dt)
 local speed=math.max(0,Info.GameSpeed.Value)
 if not Info.GameRunning.Value then Missiles:Clear() end
 Missiles:Step(dt*speed)
 for enemy,state in Active do
  if not enemy.Parent or not Info.GameRunning.Value then stop(enemy)
  else
   state.Elapsed+=if enemy:GetAttribute('Frozen') then 0 else dt*speed
   if state.Elapsed>Settings.Abilities[state.Name].Duration+0.5 then stop(enemy)
   else
    for _,entry in state.Sounds do
     local effect=entry.Sound
     if effect.Parent then
      if (speed==0 or enemy:GetAttribute('Frozen')) and effect.IsPlaying then effect:Pause();entry.Paused=true
      elseif speed>0 and not enemy:GetAttribute('Frozen') then
       effect.PlaybackSpeed=speed
       if entry.Paused then entry.Paused=nil;effect:Resume() end
      end
     end
    end
    if state.Pulse then
     state.Pulse-=if enemy:GetAttribute('Frozen') then 0 else dt*speed
     if state.Pulse<=0 then enabled(state.Folder,false);state.Pulse=nil end
    end
    if state.Slam then
     state.SlamTime+=if enemy:GetAttribute('Frozen') then 0 else dt*speed
     local progress=math.clamp((state.SlamTime-0.16)/0.4,0,1)
     state.Slam.Position=state.SlamPosition-Vector3.new(0,3*progress*progress,0)
     if progress>=1 then state.Slam:Destroy();state.Slam=nil end
    end
   end
  end
 end
 if next(Active)==nil and not Missiles:HasWork() and heartbeat then heartbeat:Disconnect();heartbeat=nil end
end
local function start(enemy,name)
 stop(enemy)
 local state={Enemy=enemy,Name=name,Sounds={},Elapsed=0}
 Active[enemy]=state
 if name=='Minigun' or name=='Railgun' then state.Folder=startFolder(enemy,name);enabled(state.Folder,false) end
 if name=='Minigun' then play(state,'Spin') end
 if not heartbeat then heartbeat=RunService.Heartbeat:Connect(step) end
end
local connection=Remote.OnClientEvent:Connect(function(action,enemy,name,position)
 if not enemy then return end
 if action=='MissileClear' then
  Missiles:Clear(enemy)
  if next(Active)==nil and not Missiles:HasWork() and heartbeat then heartbeat:Disconnect();heartbeat=nil end
  return
 end
 if action=='MissileLaunch' or action=='MissileImpact' then
  if not enemy.Parent or not Info.GameRunning.Value or type(position)~='table' then return end
  if action=='MissileLaunch' then Missiles:Launch(enemy,position)
  else Missiles:Impact(enemy,position.Id,position.Position,position.Radius) end
  if Missiles:HasWork() and not heartbeat then heartbeat=RunService.Heartbeat:Connect(step) end
  return
 end
 if action=='End' then stop(enemy);return end
 if not enemy.Parent or not Settings.Abilities[name] then return end
 if action=='Start' then start(enemy,name);return end
 local state=Active[enemy]
 if not state or state.Name~=name then return end
 if action=='ChannelEnd' then stopChannel(state)
 elseif action=='Impact' then
  if name=='Minigun' then enabled(state.Folder,true);play(state,'MingunSpray')
  elseif name=='Railgun' then
   enabled(state.Folder,true);state.Pulse=Settings.Abilities.Railgun.Duration-Settings.Abilities.Railgun.ImpactAt
  elseif name=='Slam' and position then
   local particles=Rep:FindFirstChild('Particle')
   local template=particles and particles:FindFirstChild('Slam')
   local visual=workspace:FindFirstChild('Visual')
   if template and template:IsA('BasePart') and visual then
    local effect=template:Clone();effect.Anchored=true;effect.CanCollide=false;effect.CanQuery=false
    effect.Position=position-Vector3.new(0,2,0);effect.Parent=visual
    state.Slam=effect;state.SlamPosition=effect.Position;state.SlamTime=0
   end
  end
 end
end)
script.Destroying:Connect(function()
 connection:Disconnect()
 Missiles:Clear()
 for enemy in Active do stop(enemy) end
 if heartbeat then heartbeat:Disconnect();heartbeat=nil end
end)
