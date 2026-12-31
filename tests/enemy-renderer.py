"""Run actual enemy renderer with deterministic paths, clock, and replication mocks."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
renderer=(root/'Tower Defense R/StarterPlayer/StarterPlayerScripts/EnemyRenderer.client.luau').read_text()
codec=(root/'Tower Defense R/ReplicatedStorage/GameModules/EnemySyncCodec.luau').read_text()
motion=(root/'Tower Defense R/ReplicatedStorage/GameModules/SwordmasterMotion.luau').read_text()
settings=(root/'Tower Defense R/ReplicatedStorage/GameModules/SwordmasterSettings.luau').read_text()
code='local motionSource=[====['+motion+']====]\nlocal swordSettings=[====['+settings+']====]\n'+'local source=[====['+renderer+']====]\nlocal codecSource=[====['+codec+']====]\n'+r'''
local function signal()
 local s={Entries={}}
 function s:Connect(fn) local c={Connected=true,F=fn}; function c:Disconnect() self.Connected=false end; table.insert(self.Entries,c); return c end
 function s:Fire(...) for _,c in self.Entries do if c.Connected then c.F(...) end end end
 return s
end
local function node(class,name)
 local n={Class=class,Name=name or class,Children={},Attributes={},Signals={},ChildAdded=signal(),ChildRemoved=signal()}
 setmetatable(n,{__index=function(self,key) if key=='Parent' then return rawget(self,'_Parent') end return rawget(self,key) or self.Children[key] end,
 __newindex=function(self,key,value)
  if key=='Parent' then
   local old=rawget(self,'_Parent'); if old then old.Children[self.Name]=nil; old.ChildRemoved:Fire(self) end
   rawset(self,'_Parent',value); if value then value.Children[self.Name]=self; value.ChildAdded:Fire(self) end
  else rawset(self,key,value) end
 end})
 function n:IsA(kind) return class==kind or kind=='BasePart' and class=='Part' end
 function n:FindFirstChild(key) return self.Children[key] end
 function n:WaitForChild(key) return assert(self[key],key) end
 function n:FindFirstChildOfClass(kind) for _,c in self.Children do if c:IsA(kind) then return c end end end
 n.FindFirstChildWhichIsA=n.FindFirstChildOfClass
 function n:GetChildren() local out={} for _,c in self.Children do table.insert(out,c) end return out end
 function n:GetAttribute(key) return self.Attributes[key] end
 function n:GetPropertyChangedSignal(key) if not self.Signals[key] then self.Signals[key]=signal() end return self.Signals[key] end
 return n
end
local vec
local mt={}
vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z,Dot=function(self,b) return self.X*b.X+self.Y*b.Y+self.Z*b.Z end},mt) end
mt.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
mt.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
local function frame(p,look)
 local result={Position=p,LookVector=look or vec(1,0,0)}
 function result:Lerp(other,alpha)
  local yaw=math.atan2(self.LookVector.Z,self.LookVector.X)
  local nextYaw=math.atan2(other.LookVector.Z,other.LookVector.X)
  local delta=math.atan2(math.sin(nextYaw-yaw),math.cos(nextYaw-yaw))
  local angle=yaw+delta*alpha
  return frame(vec(self.Position.X+(other.Position.X-self.Position.X)*alpha,self.Position.Y+(other.Position.Y-self.Position.Y)*alpha,self.Position.Z+(other.Position.Z-self.Position.Z)*alpha),vec(math.cos(angle),0,math.sin(angle)))
 end
 return setmetatable(result,{
  __index=function(self,key) if key=='Rotation' then return frame(vec(0,0,0),self.LookVector) end end,
  __add=function(a,b) return frame(a.Position+b,a.LookVector) end,
  __mul=function(a,b)
   local yaw=math.atan2(a.LookVector.Z,a.LookVector.X)+math.atan2(b.LookVector.Z,b.LookVector.X)
   return frame(a.Position+b.Position,vec(math.cos(yaw),0,math.sin(yaw)))
  end,
 })
end
local function lookAt(p,target)
 local delta=target-p;local length=math.sqrt(delta:Dot(delta))
 assert(length>0,'invalid look direction')
 return frame(p,vec(delta.X/length,delta.Y/length,delta.Z/length))
end
local wall=0
local world=node('Workspace'); local mobs=node('Folder','Mobs'); mobs.Parent=world
local mapContainer=node('Folder','Map'); mapContainer.Parent=world
local map=node('Folder','Arena'); map.Parent=mapContainer
local waypoints=node('Folder','Waypoints'); waypoints.Parent=map
for i=1,2 do local p=node('Part',tostring(i)); p.Position=vec((i-1)*1000,0,0); p.Parent=waypoints end
local info=node('Folder','Info'); info.Parent=world
for key,value in {GameSpeed=1,GameRunning=true,Message=''} do
 local n=node('Value',key); n.Value=value; n.Changed=signal(); n.Parent=info
end
world.CurrentCamera={CFrame={Position=vec(0,0,0),LookVector=vec(1,0,0)}}
function world:GetServerTimeNow() return wall end
local moved,batches,lastCount=0,0,0
function world:BulkMoveTo(parts,frames)
 moved+=#parts; batches+=1; lastCount=#parts
 for i,p in parts do p.CFrame=frames[i]; p.Position=frames[i].Position end
end
local builds=0
local bezier={new=function()
 builds+=1
 return {GetPathLength=function() return 1000 end,CalculateUniformCFrame=function(_,a) return frame(vec(a*1000,0,0)) end}
end}
local events=node('Folder'); for _,key in {'ReplicateMob','RotateMob','EnemySync'} do events[key]={OnClientEvent=signal()} end
events.SwordMaster=node('Folder');events.SwordMaster.Ability={OnClientEvent=signal()}
local rep={Modules=node('Folder'),GameModules=node('Folder'),WaitForChild=function(_,key) assert(key=='Events'); return events end}
rep.Modules.BezierPath='bezier'; rep.GameModules.EnemyData='data'; rep.GameModules.EnemySyncCodec='codec'; rep.GameModules.EnemyVisuals='visuals'
rep.GameModules.EnemyFreezeVisuals='ice'
rep.GameModules.SwordmasterMotion='swordMotion'
local swordConfig=assert(loadstring(swordSettings))()
local motionChunk=assert(loadstring(motionSource));setfenv(motionChunk,setmetatable({script={Parent={SwordmasterSettings='settings'}},require=function() return swordConfig end},{__index=getfenv()}));local swordMotion=motionChunk()
local codecModule=assert(loadstring(codecSource))()
local data={Settings={PathSampleCount=4,RegistrationBudget=64,RegistrationTimeout=10}}
local render=signal()
local env=setmetatable({script={Destroying=signal()},workspace=world,game={GetService=function(_,key)
 if key=='Workspace' then return world elseif key=='ReplicatedStorage' then return rep elseif key=='RunService' then return {BindToRenderStep=function(_,_,priority,fn) assert(priority==210); render:Connect(fn) end,UnbindFromRenderStep=function() end} else return {} end
end},Vector3={new=vec},CFrame={new=frame,lookAt=lookAt,Angles=function(_,y) return frame(vec(0,0,0),vec(math.cos(y),0,-math.sin(y))) end},task={spawn=function(fn) fn() end},Enum={RenderPriority={Camera={Value=200}},BulkMoveMode={FireCFrameChanged=1}},
 require=function(id) if id=='ice' then return {Clear=function() end,Update=function() end,BeginFrame=function() end} elseif id=='bezier' then return bezier elseif id=='data' then return data elseif id=='swordMotion' then return swordMotion elseif id=='visuals' then return {Attach=function() return true end,Detach=function() end,BeginFrame=function() end} else assert(id=='codec'); return codecModule end end,
 os={clock=function() return wall end}},{__index=getfenv()})
local function enemy(id,far)
 local m=node('Model','Enemy'..id)
 local root=node('Part','HumanoidRootPart'); root.Position=vec(0,0,if far then 400 else 0); root.CFrame=frame(root.Position); root.Parent=m; m.PrimaryPart=root
 local stats=node('Folder','EnemyStats'); stats.Parent=m; local speed=node('Value','Speed'); speed.Value=10; speed.Parent=stats
 local alpha=node('Value','Alpha'); alpha.Value=0; alpha.Parent=m
 m.Attributes={EnemyId=id,PathId=1,EnemyHeight=1,EnemyOffsetX=0,EnemyOffsetZ=if far then 40000 else 0}
 m.Parent=mobs
 return m
end
local initial=enemy(1,false)
local chunk=assert(loadstring(source)); setfenv(chunk,env); chunk()
local function step(dt) wall+=dt; render:Fire(dt) end
step(1/60); assert(builds==1 and lastCount==1,'existing enemies must register without a spawn event')
events.ReplicateMob.OnClientEvent:Fire(initial,1,1,1,0,0,0,10)
step(1/60); assert(lastCount==1,'duplicate registration must not duplicate rendering')
local function sync(sequence,alpha)
 codecModule.Encode({{Id=1,Alpha=alpha,Speed=0}},sequence,wall,function(r) return r.Speed end,function(packet) events.EnemySync.OnClientEvent:Fire(packet) end)
end
sync(10,0.5); step(0.1); local corrected=initial.PrimaryPart.Position.X
sync(9,0.1); step(0.1); assert(initial.PrimaryPart.Position.X==corrected,'old sync must not rewind progress')
info.GameSpeed.Value=0; info.GameSpeed:GetPropertyChangedSignal('Value'):Fire()
local paused=initial.PrimaryPart.Position.X; step(1); assert(initial.PrimaryPart.Position.X==paused)
info.GameSpeed.Value=1; info.GameSpeed:GetPropertyChangedSignal('Value'):Fire()

-- RotateMob durations are game seconds. Keep facing through impact and recovery,
-- even if the target is sold/destroyed while the enemy's movement is held.
local function setSpeed(value)
 info.GameSpeed.Value=value;info.GameSpeed:GetPropertyChangedSignal('Value'):Fire()
end
local function facingZ(sign)
 assert(initial.PrimaryPart.CFrame.LookVector.Z*sign>.99,'attack facing ended before its deadline')
end
local function pathFacing()
 assert(initial.PrimaryPart.CFrame.LookVector.X>.99,'path facing did not resume after hold/cancel')
end
for _,rate in {1,1.5,2} do
 setSpeed(rate)
 local target={Parent=true,Position=vec(initial.PrimaryPart.Position.X,1,40)}
 events.RotateMob.OnClientEvent:Fire(initial,target,4.15)
 step(1.99/rate);facingZ(1)
 step(.02/rate);facingZ(1) -- Still aimed after the two-second shot.
 target.Parent=nil
 step(2.13/rate);facingZ(1) -- Remains aimed at the last position at 4.14s.
 step(.04/rate)
 local turn=initial.PrimaryPart.CFrame.LookVector
 assert(turn.X>0 and turn.X<.99 and turn.Z>0,'return must blend after the full hold instead of snapping')
 step(.12/rate)
 assert(initial.PrimaryPart.CFrame.LookVector.X>turn.X,'return must progress toward path heading')
 step(.13/rate);pathFacing()
end
-- Moving targets update the remembered point; target loss freezes that latest point.
setSpeed(1)
local target={Parent=true,Position=vec(initial.PrimaryPart.Position.X,1,40)}
events.RotateMob.OnClientEvent:Fire(initial,target,4.15)
step(.5);facingZ(1)
target.Position=vec(initial.PrimaryPart.Position.X+40,1,40);step(.5)
local direction=initial.PrimaryPart.CFrame.LookVector
assert(direction.X>.7 and direction.Z>.7)
target.Parent=nil;step(1)
assert(initial.PrimaryPart.CFrame.LookVector==direction or math.abs(initial.PrimaryPart.CFrame.LookVector.Z-direction.Z)<1e-8,'lost target discarded the latest aim point')
-- Pausing and changing timescale do not consume or shorten the remaining hold.
setSpeed(0);step(10)
assert(math.abs(initial.PrimaryPart.CFrame.LookVector.Z-direction.Z)<1e-8)
setSpeed(2);step(2.14/2)
assert(initial.PrimaryPart.CFrame.LookVector.Z>.7)
step(.04/2);step(.25/2);pathFacing()
-- A newer request replaces the old target; an explicit clear starts a smooth return.
target.Parent=true;target.Position=vec(initial.PrimaryPart.Position.X,1,40)
events.RotateMob.OnClientEvent:Fire(initial,target,4.15);step(.1);facingZ(1)
local replacement={Parent=true,Position=vec(initial.PrimaryPart.Position.X,1,-40)}
events.RotateMob.OnClientEvent:Fire(initial,replacement,1);step(.1);facingZ(-1)
events.RotateMob.OnClientEvent:Fire(initial,nil,0);step(.05)
local returning=initial.PrimaryPart.CFrame.LookVector
assert(returning.X>0 and returning.Z<0,'clearing facing must also turn smoothly')
step(.1);pathFacing()
events.RotateMob.OnClientEvent:Fire(initial,target,0);step(.1);pathFacing()
setSpeed(1)

-- Return progress is based on game time, independent of render rate, and pauses.
data.Settings.NearRenderHz=120 -- Let every sampled test frame render.
for _,fps in {30,60,120} do
 local aim={Parent=true,Position=vec(initial.PrimaryPart.Position.X,1,40)}
 events.RotateMob.OnClientEvent:Fire(initial,aim,1);step(.1);facingZ(1)
 events.RotateMob.OnClientEvent:Fire(initial,nil,0)
 for _=1,math.floor(fps*.1) do step(1/fps) end
 local partway=initial.PrimaryPart.CFrame.LookVector
 assert(partway.X>.50 and partway.X<.55 and partway.Z>.84,'orientation at 0.1 seconds depends on FPS')
 setSpeed(0);step(10)
 assert(math.abs(initial.PrimaryPart.CFrame.LookVector.X-partway.X)<1e-8,'pause advanced return rotation')
 setSpeed(1)
 for _=1,math.ceil(fps*.16) do step(1/fps) end
 pathFacing()
end
data.Settings.NearRenderHz=60
-- Clearing twice must not restart the transition; a new attack supersedes it.
local aim={Parent=true,Position=vec(initial.PrimaryPart.Position.X,1,40)}
events.RotateMob.OnClientEvent:Fire(initial,aim,1);step(.1);facingZ(1)
events.RotateMob.OnClientEvent:Fire(initial,nil,0);step(.1)
events.RotateMob.OnClientEvent:Fire(initial,nil,0);step(.16);pathFacing()
events.RotateMob.OnClientEvent:Fire(initial,aim,1);step(.1)
events.RotateMob.OnClientEvent:Fire(initial,nil,0);step(.1)
local otherAim={Parent=true,Position=vec(initial.PrimaryPart.Position.X,1,-40)}
events.RotateMob.OnClientEvent:Fire(initial,otherAim,1);step(.1);facingZ(-1)
step(.5);facingZ(-1) -- Old return must not overwrite the new attack.
-- Blending orientation must not drag/freeze path progress or height.
events.RotateMob.OnClientEvent:Fire(initial,nil,0)
codecModule.Encode({{Id=1,Alpha=.5,Speed=10}},11,wall,function(r) return r.Speed end,function(packet) events.EnemySync.OnClientEvent:Fire(packet) end)
local beforeX=initial.PrimaryPart.Position.X
step(.1)
assert(math.abs(initial.PrimaryPart.Position.X-beforeX-1)<1e-8 and initial.PrimaryPart.Position.Y==1,'return blended position instead of only rotation')
step(.2);pathFacing()
setSpeed(1)
-- Swordmaster rotations share the same root update, pause with game time,
-- ignore stale End packets, and return to the exact path orientation.
events.SwordMaster.Ability.OnClientEvent:Fire('Start',initial,'Rage',nil,1)
step(1.5)
local spinning=initial.PrimaryPart.CFrame.LookVector
assert(spinning.X<.99 and spinning.Z>.1,'rage did not rotate inside EnemyRenderer')
setSpeed(0);step(10)
assert(math.abs(initial.PrimaryPart.CFrame.LookVector.Z-spinning.Z)<1e-8,'pause advanced the spin')
events.SwordMaster.Ability.OnClientEvent:Fire('End',initial,'Rage',nil,0)
setSpeed(2);step(.25)
assert(math.abs(initial.PrimaryPart.CFrame.LookVector.Z-spinning.Z)>.1,'stale End cleared the current spin')
step(2.1);pathFacing()
events.SwordMaster.Ability.OnClientEvent:Fire('End',initial,'Rage',nil,1)
setSpeed(1)
events.SwordMaster.Ability.OnClientEvent:Fire('Start',initial,'SwordSpin',nil,2)
step(.29);pathFacing()
step(.15);assert(initial.PrimaryPart.CFrame.LookVector.X<.99,'sword spin failed to rotate clockwise')
step(.42);pathFacing()
events.SwordMaster.Ability.OnClientEvent:Fire('End',initial,'SwordSpin',nil,2)
-- Frozen enemies must hold their current root and attack-facing pose, then resume normally.
local frozenX=initial.PrimaryPart.CFrame.Position.X
local frozenLook=initial.PrimaryPart.CFrame.LookVector
initial.Attributes.Frozen=true
step(5)
assert(initial.PrimaryPart.CFrame.Position.X==frozenX and initial.PrimaryPart.CFrame.LookVector.X==frozenLook.X,'frozen renderer advanced movement/orientation')
initial.Attributes.Frozen=false;step(.1)
assert(initial.PrimaryPart.CFrame.Position.X>frozenX,'thaw did not resume client movement')
-- Attribute replication can arrive after ChildAdded, without per-model connections.
local delayed=enemy(2,false); delayed.Attributes.EnemyHeight=nil
step(0.1); delayed.Attributes.EnemyHeight=1; step(0.1)
assert(delayed.PrimaryPart.Position.Y==1)
-- Reclaim a removed root even without a model ChildRemoved event.
initial.PrimaryPart.Parent=nil; step(0.1)
-- 5000 far enemies: numerical progress remains live, visual work is throttled.
for id=3,5002 do enemy(id,true) end
for _=1,80 do step(1/60) end
local before=moved
for _=1,60 do step(1/60) end
local farMoves=moved-before
assert(farMoves<80000 and farMoves>35000,'far rendering should be near 10Hz, not 60Hz')
assert(builds==1,'all 5000 enemies share one path sample cache')
info.GameRunning.Value=false; info.GameRunning.Changed:Fire(); local old=moved; step(0.2); assert(moved==old)
-- New match rebuilds paths and recovers existing models through the shared queue.
for _,m in mobs:GetChildren() do m.Parent=nil end
waypoints.Parent=nil
info.GameRunning.Value=true; info.GameRunning.Changed:Fire()
local fresh=enemy(6000,false); step(0.1); assert(fresh.PrimaryPart.Position.Y==0)
waypoints.Parent=map; step(0.6); assert(builds==2 and fresh.PrimaryPart.Position.Y==1,'late waypoint geometry must recover without a new match')
print('Enemy renderer passed: initial recovery, delayed metadata, deduplication, stale sync rejection, full facing duration at 1x/1.5x/2x, lost/moving targets, pause/speed changes, smooth timed returns, FPS/pause independence, return interruption, position preservation, explicit facing cancellation, root removal, 5000 far enemies at reduced visual rate, restart/cache cleanup (mock engine)')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code); f.flush(); subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
