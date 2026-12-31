"""Execute EnemyService and its runtime/effects against deterministic engine boundaries."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
paths={'freeze':'ServerScriptService/EnemySystem/EnemyFreeze.luau','resistance':'ReplicatedStorage/GameModules/EnemyResistance.luau','reward':'ServerScriptService/EnemySystem/DeathReward.luau','service':'ServerScriptService/EnemySystem/EnemyService.luau','runtime':'ServerScriptService/EnemySystem/EnemyRuntime.luau','effects':'ServerScriptService/EnemySystem/EnemyEffects.luau','bridge':'ServerScriptService/EnemySystem/LegacyEffects.luau','damage':'ServerScriptService/EnemySystem/EnemyDamage.luau','flags':'ServerScriptService/EnemySystem/EnemyFlags.luau','codec':'ReplicatedStorage/GameModules/EnemySyncCodec.luau','factory':'ServerScriptService/EnemySystem/EnemyProxyFactory.luau','targeting':'ServerScriptService/TowerSystem/Targeting.luau','index':'ServerScriptService/Simulation/SpatialIndex.luau','policy':'ServerScriptService/Simulation/TargetPolicy.luau'}
code='local sources={}\n'+'\n'.join('sources.'+k+'=[====['+(root/'Tower Defense R'/v).read_text()+']====]' for k,v in paths.items())+r'''
local function signal()
 local s={Entries={}}
 function s:Connect(fn) local c={Connected=true,F=fn}; function c:Disconnect() self.Connected=false end; table.insert(self.Entries,c); return c end
 function s:Fire(...) for _,c in self.Entries do if c.Connected then c.F(...) end end end
 return s
end
local function node(class,name)
 local n={Class=class,Name=name or class,Instance=true,Children={},Attributes={},Signals={},Value=0,ChildAdded=signal(),ChildRemoved=signal(),Packets={}}
 setmetatable(n,{__index=function(self,key) if key=='Parent' then return rawget(self,'_Parent') end; return rawget(self,key) or self.Children[key] end,
 __newindex=function(self,key,value)
  if key=='Parent' then
   local old=rawget(self,'_Parent'); if old then old.Children[self.Name]=nil; old.ChildRemoved:Fire(self) end
   rawset(self,'_Parent',value); if value then value.Children[self.Name]=self; value.ChildAdded:Fire(self) end
  else rawset(self,key,value) end
 end})
 function n:IsA(kind) return self.Class==kind or kind=='BasePart' and self.Class=='Part' end
 function n:FindFirstChild(key) return self.Children[key] end
 function n:WaitForChild(key) return assert(self.Children[key] or rawget(self,key),key) end
 function n:FindFirstChildWhichIsA(kind) for _,c in self.Children do if c:IsA(kind) then return c end end end
 function n:GetChildren() local out={} for _,c in self.Children do table.insert(out,c) end return out end
 function n:GetDescendants() local out={} for _,c in self.Children do table.insert(out,c); for _,d in c:GetDescendants() do table.insert(out,d) end end return out end
 function n:GetPropertyChangedSignal(key) if not self.Signals[key] then self.Signals[key]=signal() end; return self.Signals[key] end
 function n:SetAttribute(key,value) self.Attributes[key]=value end
 function n:GetAttribute(key) return self.Attributes[key] end
 function n:GetAttributes() return self.Attributes end
 function n:Clone()
  local copy=node(self.Class,self.Name); copy.Value=self.Value
  for key,value in pairs(self.Attributes) do copy.Attributes[key]=value end
  for _,child in self.Children do local cloned=child:Clone(); cloned.Parent=copy end
  return copy
 end
 function n:Destroy() self.Parent=nil; self.Destroyed=true end
 function n:FireAllClients(...) table.insert(self.Packets,table.pack(...)) end
 function n:FireClient(...) table.insert(self.Packets,table.pack(...)) end
 return n
end
local function add(parent,class,name,value) local n=node(class,name); if value~=nil then n.Value=value end; n.Parent=parent; return n end
local vec
vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},{__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end}) end
local function frame(position) return setmetatable({Position=position},{__add=function(a,b) return frame(a.Position+b) end}) end
local world=node('Workspace','Workspace'); local info=add(world,'Folder','Info')
for name,value in {GameSpeed=1,EnemyInGame=0,PlrValue=1,EnemyMultiplier=1,EnemyHPMultiplier=1,GameRunning=true} do add(info,'NumberValue',name,value) end
local mobs=add(world,'Folder','Mobs'); local towers=add(world,'Folder','Towers')
local wall,now,generation=0,0,1
function world:GetServerTimeNow() return wall end
local moves=0
function world:BulkMoveTo(parts,frames) moves+=1; for i,p in parts do p.CFrame=frames[i]; p.Position=frames[i].Position end end
local rep=node('Folder'); local events=add(rep,'Folder','Events')
for _,name in {'ReplicateMob','RotateMob','BaseDamaged'} do add(events,'RemoteEvent',name) end
local gm=add(rep,'Folder','GameModules'); gm.EnemySyncCodec='codec'; gm.EnemyData='data';gm.EnemyResistance='resistance'
local templates=add(rep,'Folder','Mobs')
local serial=0
local function enemy(name)
 local model=node('Model',name)
 local stats=add(model,'Folder','EnemyStats');add(stats,'IntValue','Reward',100)
 for key,value in {MaxHealth=100,Health=100,Speed=10,OrigSpeed=10,HipHeight=0} do add(stats,'NumberValue',key,value) end
 local root=add(model,'Part','HumanoidRootPart'); root.Size=vec(2,2,2); root.Position=vec(0,1,0); root.CFrame=frame(root.Position); model.PrimaryPart=root
 local hit=add(model,'Part','Hitbox'); hit.Size=vec(1,1,1); hit.CFrame=frame(vec(0,1,0)); hit.Position=hit.CFrame.Position
 function model:Clone() serial+=1; return enemy('Synthetic'..serial) end
 return model
end
local template=enemy('Synthetic'); template.Parent=templates
local map=node('Folder','Map'); local base=add(map,'Model','Base'); local bs=add(base,'Folder','EnemyStats'); add(bs,'NumberValue','Health',100000)
local path={Id=1,Length=100}
local beat=signal(); function beat:Wait() coroutine.yield() end
local kills={Value=0}
local cash=node("IntValue","Cash");cash.Value=0
local Match={Capture=function() return generation end,IsCurrent=function(g) return info.GameRunning.Value and g==generation end,Now=function() return now end,
 Wait=function(g) return info.GameRunning.Value and g==generation end,After=function() end}
local data={Settings={LightweightEnemies={Synthetic=true},SpawnBudgetPerFrame=10000,ServerPositionHz=10,ClientSyncHz=5,AlphaMirrorHz=5,SyncPacketBytes=900,BurnTick=1,BleedTick=1},Enemies={},Flags={Hidden=1,Flying=2,Invincible=4,NoCash=8,Aggro=16,Lead=32,NoStun=64,InstaKill=128,FinalBoss=256}}
local deps={hidden={RecordKill=function() end},metrics={Hit=function() end,Add=function() end},currency={TryDrop=function() return false end},data=data,match=Match,death={},paths={GetRandomPath=function() return path end,SampleCFrame=function(_,alpha) return frame(vec(alpha*100,0,0)) end}}
local parent=node('Folder'); for key,value in {EnemyFreeze='freeze',DeathReward='reward',EnemyRuntime='runtime',EnemyPaths='paths',EnemyFlags='flags',EnemyEffects='effects',EnemyDamage='damage',LegacyEffects='bridge',EnemyProxyFactory='factory'} do parent[key]=value end
local main=node('Folder'); main.TowerDeath='death'
local game={ReplicatedStorage=rep,ServerScriptService={EventCurrencySystem={Service='currency'},Simulation={HiddenWaveService='hidden',QuestMetrics='metrics',MatchService='match',SpatialIndex='index',TargetPolicy='policy'},EnemySystem={EnemyRuntime='runtime'},Main=main}}
function game:GetService(name)
 if name=='CollectionService' then return {GetTags=function() return {} end} elseif name=='Workspace' then return world elseif name=='ReplicatedStorage' then return rep elseif name=='RunService' then return {Heartbeat=beat}
 elseif name=='Players' then return {GetPlayers=function() return {{FindFirstChild=function(_,key) if key=='Kills' then return kills elseif key=='Cash' then return cash end end}} end} else return {} end
end
local env=setmetatable({game=game,workspace=world,script={Parent=parent},Vector3={new=vec},CFrame={new=frame},
 Instance={new=function(class) local n=node(class); if class=='Part' then n.Position=vec(0,0,0) end; return n end},Enum={BulkMoveMode={FireCFrameChanged=1}},
 typeof=function(value) return type(value)=='table' and value.Instance and 'Instance' or typeof(value) end},{__index=getfenv()})
local function load(id)
 if deps[id] then return deps[id] end
 local fn=assert(loadstring(assert(sources[id],id))); setfenv(fn,env); local result=fn(); deps[id]=result; return result
end
env.require=load
local service=load('service'); local runtime=deps.runtime
local function step(dt)
 wall+=dt; now+=dt*info.GameSpeed.Value; beat:Fire(dt)
end
local function speed(value) info.GameSpeed.Value=value; info.GameSpeed:GetPropertyChangedSignal('Value'):Fire() end
service.Spawn('Synthetic',5000,0,1,1,map)
assert(#runtime.GetActiveList()==5000 and info.EnemyInGame.Value==5000)
for _,r in runtime.GetActiveList() do assert(#r.Connections==0 and r.LegacyBurn and r.Model:GetAttribute('EnemyHeight')==1) end
local originalIndex=load('index'); local grid
local originalNew=originalIndex.new
originalIndex.new=function(size) grid=originalNew(size); return grid end
local targeting=load('targeting')
targeting.Visit(vec(0,0,0),100000,function() end)
assert(grid.Count==5000)
step(0.2)
local sync=events:FindFirstChild('EnemySync'); assert(#sync.Packets==46)
for _,args in sync.Packets do assert(buffer.len(args[1])<=900) end
local diagnostics=service.GetDiagnostics()
assert(diagnostics.ActiveEnemies==5000 and diagnostics.LightweightEnemies==5000 and diagnostics.LastSyncPackets==46 and diagnostics.LastSyncBytesPerClient==40644)
local first=runtime.GetActiveList()[1]; local alpha=first.Alpha
assert(alpha>0 and moves==1)
first.LegacyBurn.Value=3; first.LegacyBurnDamage.Value=7; step(0.01)
assert(first.LegacyBurn.Value==0 and first.BurnUntil>now)
speed(0); local paused=first.Alpha; local health=first.Health; local expiry=first.BurnUntil
step(3); assert(first.Alpha==paused and first.Health==health and first.BurnUntil==expiry)
speed(2); step(0.5); assert(first.Alpha>paused and first.Health==health-7,'burn must use game seconds')
service.ApplyStun(first,2); local stopped=first.Alpha
step(0.5); assert(first.Alpha==stopped)
step(0.6); assert(first.Alpha>stopped)

-- Actual effect/service/bridge integration uses tiers once, including the legacy NoStun bit.
local Effects=load('effects');local Bridge=load('bridge')
local probe=runtime.GetActiveList()[2]
local noStun=add(probe.Stats,'BoolValue','NoStun',true)
local stunTier=add(probe.Stats,'IntValue','StunValue',1)
probe.Flags=bit32.bor(probe.Flags,data.Flags.NoStun)
for tier,seconds in {1.6,1.2,.8,.4,.02,0} do
 stunTier.Value=tier;probe.StunUntil=0
 probe.LegacyStun.Value=2;Bridge.Poll(probe,now)
 assert(probe.LegacyStun.Value==0)
 assert(math.abs(probe.StunUntil-(if seconds>0 then now+seconds else 0))<1e-8,'stun tier '..tier..' must be scaled only once')
 assert(probe.LegacyIsStunned.Value==(seconds>0))
 Bridge.Poll(probe,now+seconds+.001)
 assert(not probe.LegacyIsStunned.Value,'expired stun marker must reset at tier '..tier)
end
stunTier.Value=1;probe.StunUntil=0;service.ApplyStun(probe,2)
local expiry=probe.StunUntil;Effects.ApplyStun(probe,.5,now+.1)
assert(probe.StunUntil==expiry,'shorter overlapping stun must not shorten an active stun')
probe.StunUntil=0;stunTier:Destroy();service.ApplyStun(probe,2)
assert(probe.StunUntil==0,'old NoStun template still immune without StunValue')
noStun.Value=false;service.ApplyStun(probe,2);assert(probe.StunUntil==now+2,'false marker disables static NoStun bit')
noStun:Destroy();probe.Flags=bit32.band(probe.Flags,bit32.bnot(data.Flags.NoStun));probe.StunUntil=0
local lead=add(probe.Stats,'BoolValue','Lead',true);local armor=add(probe.Stats,'IntValue','ArmorValue',1)
probe.MaxHealth=100000;probe.MaxHealthValue.Value=100000;probe.Health=100000;probe.HealthValue.Value=100000
for tier,amount in {400,300,200,100,5,0} do
 armor.Value=tier;local before=probe.Health
 assert(service.Damage(probe,500)==amount and probe.Health==before-amount,'runtime damage armor tier '..tier)
 assert(service.Damage(probe,500,nil,true)==500,'runtime detection bypass tier '..tier)
end
armor.Value=1;Effects.ApplyBurn(probe,3,100,now,false)
local before=probe.Health;Effects.Update(probe,now+1,service.Damage)
assert(probe.Health==before-80,'burn must apply armor once')
Effects.ApplyBurn(probe,3,110,now+1,true);before=probe.Health;Effects.Update(probe,now+2,service.Damage)
assert(probe.Health==before-110,'burn remembers detection from its source')
Effects.ApplyBurn(probe,3,90,now+2,false);assert(probe.BurnLeadDetection==true,'weaker DOT must not steal detection from stronger DOT')
Effects.Update(probe,now+10,service.Damage);assert(probe.BurnDamage==0 and probe.BurnLeadDetection==nil)
probe.LegacyBleed.Value=4;probe.LegacyBleedDamage.Value=100;probe.LegacyBleedMultiplier.Value=2
probe.LegacyBleed.Parent:SetAttribute('BleedLeadDetection',false);Bridge.Poll(probe,now)
before=probe.Health;Effects.Update(probe,now+1,service.Damage)
assert(probe.Health==before-160,'legacy bleed multiplier then armor')
Effects.Update(probe,now+10,service.Damage);assert(probe.BleedLeadDetection==nil)
probe.HealthValue.Value-=80;before=probe.Health;step(.001)
assert(probe.Health==before-80,'legacy direct health writes must not apply armor twice')
lead:Destroy();armor:Destroy()
-- Freeze runs inside the same server simulation, preserving raw speed and all existing effects.
local Freeze=load('freeze')
probe.MaxHealth=10000;probe.MaxHealthValue.Value=10000;probe.Health=10000;probe.HealthValue.Value=10000
probe.BurnUntil=0;probe.BleedUntil=0;probe.StunUntil=0
assert(service.ApplyFreeze(probe.Model,250))
assert(probe.FreezeAmount==250 and Freeze.SpeedMultiplier(probe)==.95 and probe.SpeedValue.Value==10)
local at=probe.Alpha;step(.1)
assert(math.abs(probe.Alpha-at-.019)<1e-9,'5% buildup must slow authoritative movement by 5% at double speed')
service.ApplyFreeze(probe,4750);assert(probe.Frozen and probe.Model:GetAttribute('Frozen'))
at=probe.Alpha;step(1);assert(probe.Alpha==at and probe.SpeedValue.Value==10)
speed(0);local built=probe.FreezeAmount;step(100);assert(probe.FreezeAmount==built and probe.Frozen)
speed(1);step(3);assert(probe.FreezeAmount==5000)
step(1);assert(probe.FreezeAmount==4750 and probe.Frozen,'full freeze thaws at 5% of threshold per game second after five idle seconds')
-- Finish thaw through explicit state updates, without moving the rest of the synthetic horde.
Freeze.Update(probe,now+19)
assert(probe.FreezeAmount==0 and not probe.Frozen and probe.SpeedValue.Value==10)
assert(#probe.Connections==0,'freeze must not add per-enemy update listeners')
-- Killing a runtime twice updates counts only once.
local before=info.EnemyInGame.Value; service.Damage(first,100000); service.Destroy(first,'Killed')
assert(info.EnemyInGame.Value==before-1 and runtime.GetById(first.Id)==nil and kills.Value==1)
assert(cash.Value==100 and #events.Children.EnemyReward.Packets==1,'proxy reward lost or kill paid twice')
service.OnDeath(first);assert(cash.Value==100)
local escaped=runtime.GetActiveList()[1];escaped.Alpha=.99999;step(.1)
assert(escaped.Cleaned and cash.Value==100 and #events.Children.EnemyReward.Packets==1,'base entry paid kill bonus')
-- Remove the model externally; the simulation reclaims its runtime next frame.
local external=runtime.GetActiveList()[1]; external.Model:Destroy(); step(0.01)
assert(external.Cleaned)
info.GameRunning.Value=false; generation+=1; step(0.01)
assert(#runtime.GetActiveList()==0 and info.EnemyInGame.Value==0 and grid.Count==0,'index must release dead models without another query')
local count=#mobs:GetChildren(); service.Spawn('Synthetic',10,0,1,1,map); assert(#mobs:GetChildren()==count)
-- A new match uses the same scheduler without inheriting old objects.
info.GameRunning.Value=true; speed(1); service.Spawn('Synthetic',20,0,1,1,map); assert(#runtime.GetActiveList()==20)
info.GameRunning.Value=false; step(0.01); assert(#runtime.GetActiveList()==0 and info.EnemyInGame.Value==0)
info.GameRunning.Value=true; speed(0)
local pausedSpawn=coroutine.create(function() service.Spawn('Synthetic',1,0,1,1,map) end)
assert(coroutine.resume(pausedSpawn)); assert(#runtime.GetActiveList()==0 and coroutine.status(pausedSpawn)=='suspended')
speed(1); assert(coroutine.resume(pausedSpawn)); assert(#runtime.GetActiveList()==1)
info.GameRunning.Value=false; step(0.01)
info.GameRunning.Value=true; data.Settings.SpawnBudgetPerFrame=3
local spawning=coroutine.create(function() service.Spawn('Synthetic',10,0,1,1,map) end)
assert(coroutine.resume(spawning)); assert(#runtime.GetActiveList()==3 and coroutine.status(spawning)=='suspended')
step(0.01); assert(coroutine.resume(spawning)); assert(#runtime.GetActiveList()==6)
info.GameRunning.Value=false; step(0.01); assert(coroutine.resume(spawning))
assert(#runtime.GetActiveList()==0 and coroutine.status(spawning)=='dead','budget waits must cancel at match end')
info.GameRunning.Value=true; info.EnemyMultiplier.Value=4
service.Spawn('Synthetic',1,0,1,1,map,{NoMultiply=true})
assert(#runtime.GetActiveList()==1,'secret boss spawn must bypass enemy-count multipliers')
info.GameRunning.Value=false;step(.01)
print('Enemy service passed: 5000 live runtimes, bounded sync, zero legacy effect connections, pause/speed, burn/stun, idempotent death, external removal, match restart (mock engine)')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code); f.flush(); subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
