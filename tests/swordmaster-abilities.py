"""Execute Swordmaster's real factory/queue/impacts with real task ownership and a game clock."""
from pathlib import Path
import subprocess
import tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R'
paths={
 'engine':root/'tests/fixtures/settings-engine.luau',
 'settings':base/'ReplicatedStorage/GameModules/SwordmasterSettings.luau',
 'clock':base/'ServerScriptService/Simulation/MatchClock.luau',
 'tasks':base/'ServerScriptService/Simulation/TaskScope.luau',
 'scope':base/'ServerScriptService/EnemyAttacks/BossScope.luau',
 'damage':base/'ServerScriptService/EnemyAttacks/Behaviors/TowerDamage.luau',
 'unitDamage':base/'ServerScriptService/EnemyAttacks/Behaviors/UnitAreaDamage.luau',
 'stun':base/'ServerScriptService/TowerSystem/StunLifetime.luau',
 'boss':base/'ServerScriptService/EnemyAttacks/Bosses/Swordmaster.luau',
}
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local engine=assert(loadstring(sources.engine))();local signal=engine.Signal
local function node(class,name,parent)
 local n=engine.Node(class,name,parent);local basic=n.IsA
 rawset(n,'IsA',function(self,kind) return (kind=='BasePart' and class=='Part') or basic(self,kind) end)
 rawset(n,'FindFirstChildOfClass',n.FindFirstChildWhichIsA)
 return n
end
local function val(parent,name,amount,class) local n=node(class or 'NumberValue',name,parent);n.Value=amount;return n end
local vec
local vector={}
vector.__index=function(v,k)
 if k=='Magnitude' then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
 if k=='Unit' then local m=v.Magnitude;return vec(v.X/m,v.Y/m,v.Z/m) end
 if k=='Dot' then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
end
vector.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vector.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},vector) end
local world=node('Workspace','Workspace');local mobs=node('Folder','Mobs',world);local towers=node('Folder','Towers',world)
local units=node('Folder','Units',world)
local map=node('Folder','Arena',node('Folder','Map',world))
local info=node('Folder','Info',world);local speed=val(info,'GameSpeed',1);val(info,'PlrValue',2)
local mods=node('Folder','Modifiers',info);local wish=val(mods,'Death Wish',false,'BoolValue')
local wishInfo=node('Folder','DeathWishInfo',mods);val(wishInfo,'EcoDebuff',.5)
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep);node('ModuleScript','SwordmasterSettings',gm)
local events=node('Folder','Events',rep);local doom=node('Folder','SwordMaster',events)
local beat=signal();local clock=assert(loadstring(sources.clock))().new();clock:Begin()
local wall=0;local logs={};local jobs={};local warnings={};local runtime={};local face={};local casts={};local tracked={}
local function log(kind,...) table.insert(logs,{At=clock.Time,Kind=kind,Args=table.pack(...)}) end
local function remote(name,parent)
 local n=node('RemoteEvent',name,parent or events)
 function n:FireAllClients(...) log(name,...) end
 function n:FireClient(...) log(name,...) end
 return n
end
for _,name in {'AnimateTowerDeath','Stomp','BPCurrency','LightningImpactFX'} do remote(name) end
remote('Ability',doom)
local summon=node('BindableEvent','SummonEnemy',events);function summon:Fire(...) log('SummonEnemy',...) end
local players=node('Folder','Players')
for i=1,2 do local p=node('Player','P'..i,players);val(p,'Cash',0) end
function players:GetPlayers() return self:GetChildren() end
local Match={Capture=function() return clock.Generation end,IsCurrent=function(g) return clock:IsCurrent(g) end,Now=function() return clock.Time end}
function Match.Wait(g,seconds,active)
 local deadline=clock.Time+math.max(0,seconds or 0)
 while Match.IsCurrent(g) and (not active or active()) and clock.Time<deadline-1e-9 do coroutine.yield(deadline) end
 return Match.IsCurrent(g) and (not active or active())
end
Match.After=function(_,seconds,fn) return clock:After(clock.Generation,seconds,fn) end
local function resume(job)
 local ok,deadline=coroutine.resume(job.Thread);assert(ok,deadline)
 job.At=if coroutine.status(job.Thread)=='dead' then math.huge else deadline
end
local native={}
function native.spawn(fn,...)
 local args=table.pack(...)
 local thread=if type(fn)=='thread' then fn else coroutine.create(function() fn(table.unpack(args,1,args.n)) end)
 local job={Thread=thread};table.insert(jobs,job);resume(job);return thread
end
function native.cancel(thread) if coroutine.status(thread)=='suspended' then coroutine.close(thread) end end
local death={KillTower=function(tower)
 log('Kill',tower)
 tower.Config.Health.HealthValue.Value=0;tower:SetAttribute('Dying',true)
end}
Match.ForEnemy=function() return Match end
local deps={match=Match,death=death,runtime={Get=function(model) return runtime[model] end},mob={GetClosestWaypointPath=function() return {},100,{} end,Summon=function(...) log('Spawn',...) end,FacePart=function(enemy,part,duration) table.insert(face,{Boss=enemy,Part=part,Duration=duration,At=clock.Time}) end}}
local game={ServerScriptService={Simulation={MatchService='match',TaskScope='tasks'},EnemySystem={EnemyRuntime='runtime'},TowerSystem={StunLifetime='stun'},Main={Mob='mob',TowerDeath='death'}}}
function game:GetService(name)
 if name=='Players' then return players elseif name=='ReplicatedStorage' then return rep elseif name=='RunService' then return {Heartbeat=beat} elseif name=='TweenService' then return {} end
 error(name)
end
local env=setmetatable({game=game,workspace=world,task=native,os={clock=function() return wall end},Vector3={new=vec},
 Instance={new=function(class) return node(class,class) end},Enum={AnimationPriority={Action4=4},RaycastFilterType={Include=1}},RaycastParams={new=function() return {} end},
 typeof=function(v) if type(v)=='table' and v.Connected~=nil and v.Disconnect then return 'RBXScriptConnection' end;return type(v)=='table' and v.Class and 'Instance' or typeof(v) end,
 warn=function(message) table.insert(warnings,message) end,script={Parent={Parent={BossScope='scope',Behaviors={UnitAreaDamage='unitDamage',TowerDamage='damage'}}}}},{__index=getfenv()})
local function load(id)
 if type(id)=='table' and id.Name=='SwordmasterSettings' then id='settings' end
 if deps[id] then return deps[id] end
 local fn=assert(loadstring(sources[id],id));setfenv(fn,env);deps[id]=fn();return deps[id]
end
env.require=load
local settings=load('settings');local factory=load('boss')
function world:Raycast() return nil end
assert(settings.SpawnEMPDelay==8 and settings.EnrageRatio==.25 and settings.Abilities.ShieldRegen.Cooldown==60 and settings.Abilities.SwordRain.Radius==2 and settings.Recovery==4)
local managerAt=clock.Time
local function runManagers()
 for _,entry in casts do
  local record=runtime[entry.Boss]
  if not entry.Cancelled and record.HealthValue.Value>0 then entry.Behavior.Run(function() return Match.IsCurrent(clock.Generation) and record.HealthValue.Value>0 end) end
 end
end
local function advance(seconds)
 local goal=clock.Time+seconds
 while clock.Time<goal-1e-9 do
  local nextAt=math.min(goal,managerAt)
  for _,job in jobs do if coroutine.status(job.Thread)=='suspended' then nextAt=math.min(nextAt,job.At) end end
  local dt=math.max(0,nextAt-clock.Time)
  wall+=dt/math.max(speed.Value,1e-6);clock:Advance(dt/math.max(speed.Value,1e-6),speed.Value)
  for _,job in jobs do if coroutine.status(job.Thread)=='suspended' and job.At<=clock.Time+1e-9 then resume(job) end end
  if managerAt<=clock.Time+1e-9 then runManagers();managerAt=clock.Time+.1 end
  beat:Fire()
 end
end
local function paused(seconds) wall+=seconds;clock:Advance(seconds,0);beat:Fire() end
local serial=0
local function tower(x,z,options)
 options=options or {};serial+=1
 local t=node('Model','Tower'..serial,towers);local cfg=node('Folder','Config',t);local hp=node('Folder','Health',cfg)
 val(hp,'HealthValue',options.Health or 1000);val(hp,'MaxHealth',1000)
 if options.Flying then val(cfg,'Flying',true,'BoolValue');val(cfg,'DPS',options.DPS or 1);val(cfg,'SellValue',100) end
 if options.Cliff then val(cfg,'CliffTower',true,'BoolValue') end
 local root=node('Part','HumanoidRootPart',t);root.Position=vec(x,0,z or 0);root.Size=vec(2,2,2);t.PrimaryPart=root
 return t
end
local function makeBoss(name,maxHP,initialCooldown,keepOthers,opening)
 if not keepOthers then
 for _,entry in casts do if not entry.Cancelled then entry.Cancelled=true;entry.Behavior.Cancel() end end
 for _,t in towers:GetChildren() do t.Parent=nil end
 for _,u in units:GetChildren() do u.Parent=nil end
 end
 for _,ability in settings.Order do settings.Abilities[ability].Cooldown=if ability==name or name=='all' then (initialCooldown or 1) else 1000 end
 local b=node('Model','Swordmaster',mobs);local stats=node('Folder','EnemyStats',b)
 local hp=val(stats,'Health',maxHP or 250000);val(stats,'MaxHealth',maxHP or 250000);val(stats,'Speed',8);val(stats,'OrigSpeed',8)
 local root=node('Part','HumanoidRootPart',b);root.Position=vec(0,0,0);b.PrimaryPart=root
 local hit=node('Part','Hitbox',b);hit.Position=root.Position;hit.CFrame={Position=root.Position}
 local missiles=node('Model','Missiles',b);local cannon=node('Part','Cannon',missiles);local start=node('Attachment','Start',cannon);start.WorldCFrame={Position=vec(0,5,0)}
 local shield=node('Folder','ShieldHealth',stats);val(shield,'Health',1000);val(shield,'MaxHealth',10000)
 for _,sound in {'Scream','SwordThrow','EMP','Summon','Rage','SwordSpin','Regeneration'} do node('Sound',sound,root) end
 local animations=node('Folder','Animations',b);local controller=node('AnimationController','AnimationController',b);local animator=node('Animator','Animator',controller)
 function controller:FindFirstChildOfClass(k) return self:FindFirstChildWhichIsA(k) end
 function b:FindFirstChildOfClass(k) return self:FindFirstChildWhichIsA(k) end
 for _,cfg in settings.Abilities do local a=node('Animation',cfg.Animation,animations);a.Length=cfg.Duration*2 end
 function animator:LoadAnimation(animation)
  local tr=node('AnimationTrack',animation.Name);tr.Length=animation.Length;tr.Boss=b
  rawset(tr,'Play',function(self)
   for _,other in tracked do assert(not (other.Boss==b and other.IsPlaying),'ability animations overlap') end
   self.IsPlaying=true
  end)
  function tr:AdjustSpeed(rate) self.Speed=rate end
  table.insert(tracked,tr);return tr
 end
 runtime[b]={Model=b,Health=hp.Value,HealthValue=hp,MatchGeneration=clock.Generation}
 hp.Changed:Connect(function(v) runtime[b].Health=v end)
 local openingDelay=settings.SpawnEMPDelay
 if not opening then settings.SpawnEMPDelay=nil end
 local behavior=factory(b);behavior.Attach()
 settings.SpawnEMPDelay=openingDelay
 table.insert(casts,{Boss=b,Behavior=behavior})
 managerAt=clock.Time
 return b,behavior
end
local function rows(kind,action,boss)
 local out={}
 for _,entry in logs do if entry.Kind==kind and (not action or entry.Args[1]==action) and (not boss or entry.Args[2]==boss) then table.insert(out,entry) end end
 return out
end
local function start(b)
 local deadline=clock.Time+2
 while not b:GetAttribute('SwordmasterAbilityActive') and clock.Time<deadline do advance(.001) end
 assert(b:GetAttribute('SwordmasterAbilityActive'))
 return rows('Ability','Start',b)[1].At
end
local function hp(t) return t.Config.Health.HealthValue.Value end
local function unit(amount)
 local u=node('Model','Unit',units);local stats=node('Folder','EnemyStats',u);val(stats,'Health',amount)
 local hitbox=node('Part','Hitbox',u);hitbox.Position=vec(5000,0,0)
 return u
end
local b,behavior=makeBoss('SwordThrow');local primary=tower(3);local splash=tower(6);local far=tower(6.001)
local at=start(b)
assert(b.EnemyStats.Speed.Value==0 and face[#face].Duration==1.17)
advance(.549);assert(hp(primary)==1000 and #rows('Ability','SwordLaunch',b)==0)
advance(.001);assert(#rows('Ability','SwordLaunch',b)==1)
advance(.149);assert(hp(primary)==1000)
advance(.0011);assert(hp(primary)==700 and hp(splash)==850 and hp(far)==1000)
assert(primary.Config.Stunned.Value==5 and not splash.Config.Stunned)
advance(.469);assert(b:GetAttribute('SwordmasterAbilityActive'))
advance(.001);assert(not b:GetAttribute('SwordmasterAbilityActive') and b.EnemyStats.Speed.Value==8)
behavior.Cancel();advance(4.531);assert(not primary.Config.Stunned,'dead caster stranded thrown-sword stun')
-- Five swords fall from 100 studs; each impact does 600, with a ten-second stun.
b,behavior=makeBoss('SwordRain');primary=tower(10,0,{Health=10000});at=start(b)
advance(.599);assert(hp(primary)==10000)
advance(.0011);assert(hp(primary)==9400 and primary.Config.Stunned.Value==10)
advance(2.4)
assert(hp(primary)==7000 and #rows('Ability','SwordLaunch',b)==5 and #rows('Ability','SwordImpact',b)==5)
assert(not b:GetAttribute('SwordmasterAbilityActive'))
for index,entry in rows('Ability','SwordLaunch',b) do
 local data=entry.Args[4]
 assert(data.From.Y-data.To.Y==100 and math.abs(entry.At-at-(index-1)*.6)<1e-7)
end
-- Finish the five-sword rain even if its only target dies on the first hit.
b,behavior=makeBoss('SwordRain');primary=tower(10,0,{Health=500});at=start(b)
advance(3.001);assert(hp(primary)==0 and #rows('Ability','SwordLaunch',b)==5 and #rows('Ability','SwordImpact',b)==5)
-- Radius uses ground-plane distance, so the 2-stud splash still hits tower bodies.
b,behavior=makeBoss('SwordRain');primary=tower(10,0,{Health=10000});at=start(b)
splash=tower(12,0,{Health=10000});far=tower(12.001,0,{Health=10000})
advance(.6001);assert(hp(primary)==9400 and hp(splash)==9400 and hp(far)==10000)
behavior.Cancel();advance(5);assert(#rows('Ability','SwordImpact',b)==1,'cancelled rain still damaged towers')
-- 140 DPS over precisely 0.3--2.9 = 364 damage, independent of target distance.
b,behavior=makeBoss('FireBreathe');primary=tower(1);far=tower(5000)
local fireAir=tower(.1,0,{Flying=true});local fireAviator=tower(.2);val(fireAviator.Config,'Aviator',true,'BoolValue')
local fireFalse=tower(.3);val(fireFalse.Config,'Flying',false,'BoolValue')
local side=tower(1,10);local behind=tower(-1,0)
local half=math.rad(27.5)
local edge=tower(math.cos(half)*20,math.sin(half)*20)
local oppositeEdge=tower(math.cos(half)*20,-math.sin(half)*20)
local outside=tower(math.cos(half+.0001)*20,math.sin(half+.0001)*20)
local previousHP=hp(primary);local fireHits=0
primary.Config.Health.HealthValue.Changed:Connect(function(value)
 local damage=previousHP-value;assert(damage>0 and damage==math.floor(damage),'fractional Fire Breathe damage')
 previousHP=value;fireHits+=1
end)
at=start(b)
assert(face[#face].Part~=fireAir.PrimaryPart and face[#face].Part~=fireAviator.PrimaryPart,'Fire Breathe faced an immune airborne target')
advance(.499);assert(hp(primary)==1000)
paused(5);assert(hp(primary)==1000)
advance(.0011);assert(math.abs(hp(primary)-972)<1e-6)
advance(2.4);assert(math.abs(hp(primary)-636)<1e-6 and math.abs(hp(far)-636)<1e-6)
advance(.2);assert(math.abs(hp(primary)-636)<1e-6 and not b:GetAttribute('SwordmasterAbilityActive'))
assert(hp(fireAir)==1000 and hp(fireAviator)==1000 and hp(fireFalse)==636 and fireHits==13)
assert(hp(side)==1000 and hp(behind)==1000 and hp(outside)==1000,'Fire Breathe escaped its forward cone')
assert(hp(edge)==636 and hp(oppositeEdge)==636,'both 27.5-degree boundaries must be inside the 55-degree cone')

-- Fractional DPS remains integer per hit, preserves carry, and floors the total.
local oldDPS=settings.Abilities.FireBreathe.DPS;settings.Abilities.FireBreathe.DPS=141.5
b,behavior=makeBoss('FireBreathe');primary=tower(1);at=start(b)
local previous=hp(primary)
primary.Config.Health.HealthValue.Changed:Connect(function(value)
 local damage=previous-value;assert(damage==math.floor(damage),'fractional configured DPS escaped flooring');previous=value
end)
advance(3.001);assert(hp(primary)==1000-math.floor(141.5*2.6))
settings.Abilities.FireBreathe.DPS=oldDPS
-- An air-only pool cannot start Fire Breathe or Sword Spin.
for _,name in {'FireBreathe','SwordSpin'} do
 b,behavior=makeBoss(name);local immune=tower(1,0,{Flying=true});local otherAir=tower(2);val(otherAir.Config,'Aviator',true,'BoolValue')
 advance(2);assert(#rows('Ability','Start',b)==0 and hp(immune)==1000 and hp(otherAir)==1000)
end
-- Scream: 1000 within five studs, 185 elsewhere and to every live unit.
b,behavior=makeBoss('Scream');primary=tower(5,0,{Health=5000});far=tower(5.001,0,{Health=5000});local u=unit(2000);at=start(b)
advance(.769);assert(hp(primary)==5000 and u.EnemyStats.Health.Value==2000)
advance(.0011);assert(hp(primary)==4000 and hp(far)==4815 and u.EnemyStats.Health.Value==1815)
-- EMP's true Flying/Aviator bools have their own damage and stun; false is ordinary.
b,behavior=makeBoss('EMP');primary=tower(1,0,{Health=2000});local flying=tower(2,0,{Health=2000,Flying=true});local aviator=tower(3,0,{Health=2000});val(aviator.Config,'Aviator',true,'BoolValue')
local notFlying=tower(4,0,{Health=2000});val(notFlying.Config,'Flying',false,'BoolValue');at=start(b)
advance(.599);assert(hp(primary)==2000)
advance(.0011);assert(hp(primary)==1800 and hp(flying)==1200 and hp(aviator)==1200 and hp(notFlying)==1800)
assert(primary.Config.Stunned.Value==5 and flying.Config.Stunned.Value==8 and aviator.Config.Stunned.Value==8 and notFlying.Config.Stunned.Value==5)
advance(.55);assert(#rows('Ability','ChannelEnd',b)==1)
-- Spin's impact and recovery are independent of stun expiry.
b,behavior=makeBoss('SwordSpin');primary=tower(5);far=tower(5.001)
local spinAir=tower(1,0,{Flying=true});local spinAviator=tower(2);val(spinAviator.Config,'Aviator',true,'BoolValue')
at=start(b)
advance(.299);assert(hp(primary)==1000)
advance(.0011);assert(hp(primary)==750 and hp(far)==1000 and primary.Config.Stunned.Value==3)
assert(hp(spinAir)==1000 and hp(spinAviator)==1000 and not spinAir.Config.Stunned and not spinAviator.Config.Stunned)
advance(.55);assert(not b:GetAttribute('SwordmasterAbilityActive') and b.EnemyStats.Speed.Value==8)
-- Regeneration runs on the requested sixty-second interval and caps at max shield.
b,behavior=makeBoss('ShieldRegen',nil,60)
local optionalAnimation=b.Animations.ShieldRegen;optionalAnimation.Parent=nil
local trackCount=#tracked
advance(59.999);assert(#rows('Ability','Start',b)==0)
advance(.102);assert(b.EnemyStats.ShieldHealth.Health.Value==6000 and b.EnemyStats.Speed.Value==8)
assert(b:GetAttribute('SwordmasterAbilityActive') and b:GetAttribute('SwordmasterAnimationActive')==false and #tracked==trackCount)
assert(rows('Ability','Start',b)[1].Args[4].BlockWalk==false,'missing optional animation stopped Walk')
advance(.5);assert(not b:GetAttribute('SwordmasterAbilityActive'))
b.EnemyStats.ShieldHealth.Health.Value=9000
optionalAnimation.Parent=b.Animations
advance(60.1);assert(b.EnemyStats.ShieldHealth.Health.Value==10000 and #rows('Ability','Start',b)==2)
assert(rows('Ability','Start',b)[2].Args[4].BlockWalk==true and #tracked==trackCount+1,'available optional track did not replace Walk')
-- Summon resolves the configured roster through existing path-aware summon ownership.
b,behavior=makeBoss('Summon');at=start(b)
advance(.799);local spawnBefore=#rows('Spawn')
advance(.0011);local spawns=rows('Spawn')
assert(#spawns-spawnBefore==4)
for index,expected in {{'Endbringer',1},{'Glider',3},{'Dark Knight',2},{'Enforcer',1}} do
 local args=spawns[spawnBefore+index].Args
 assert(args[1]==expected[1] and args[2]==expected[2] and args[4]==1 and args[5]==1 and args[12]())
end
advance(2.399);assert(b:GetAttribute('SwordmasterAbilityActive'))
advance(.001);assert(not b:GetAttribute('SwordmasterAbilityActive'))
behavior.Cancel();assert(not spawns[#spawns].Args[12]())
-- Rage triggers at 25%, never interrupts a cast, and performs rage/scream/summon once.
b,behavior=makeBoss('none',1000000);primary=tower(4,0,{Health=10000});far=tower(100,0,{Health=10000});u=unit(10000)
b.EnemyStats.Health.Value=260000;advance(.1);assert(#rows('Ability','Start',b)==0)
b.EnemyStats.Health.Value=250000;at=start(b)
assert(rows('Ability','Start',b)[1].Args[3]=='Rage')
advance(.499);assert(hp(primary)==10000 and u.EnemyStats.Health.Value==10000)
advance(.0011);assert(hp(primary)==9700 and u.EnemyStats.Health.Value==9400)
advance(.5);assert(hp(primary)==9500 and hp(far)==9500 and u.EnemyStats.Health.Value==9200 and primary.Config.Stunned.Value==8)
advance(5);assert(#rows('Ability','ChannelEnd',b)==1 and b:GetAttribute('SwordmasterAbilityActive'))
advance(.5);assert(not b:GetAttribute('SwordmasterAbilityActive') and b.EnemyStats.Speed.Value==10.4)
advance(13)
local starts=rows('Ability','Start',b)
assert(#starts==3 and starts[1].Args[3]=='Rage' and starts[2].Args[3]=='Scream' and starts[3].Args[3]=='Summon')
assert(starts[2].At>=at+6.5+settings.Recovery-1e-7 and starts[3].At>=starts[2].At+1.72+settings.Recovery-1e-7)
b.EnemyStats.Health.Value=500000;advance(.1);b.EnemyStats.Health.Value=200000;advance(10)
assert(#rows('Ability','Start',b)==3,'rage fired more than once')
-- Bounded FIFO, full movement hold, priorities and recovery under repeated manager calls.
b,behavior=makeBoss('all');primary=tower(1,0,{Health=100000});at=start(b)
for _=1,100 do behavior.Run(function() return true end) end
assert(#rows('Ability','Start',b)==1)
b.EnemyStats.Health.Value=50000;advance(.6)
assert(#rows('Ability','Start',b)==1 and b:GetAttribute('SwordmasterCurrentAbility')=='SwordThrow')
advance(.58);assert(not b:GetAttribute('SwordmasterAbilityActive'))
advance(4.1);assert(rows('Ability','Start',b)[2].Args[3]=='Rage')
advance(6.6);advance(4.1);assert(rows('Ability','Start',b)[3].Args[3]=='Scream')
-- Caster death cancels pending impacts, while committed deaths/stuns finish independently.
b,behavior=makeBoss('EMP');primary=tower(1,0,{Health=150});far=tower(100);at=start(b)
advance(.6);assert(hp(primary)==0 and primary:GetAttribute('Dying') and hp(far)==800 and far.Config.Stunned.Value==5)
b.EnemyStats.Health.Value=0;behavior.Cancel();advance(.5)
assert(primary:GetAttribute('Dying') and not b:GetAttribute('SwordmasterAbilityActive'))
advance(4.501);assert(not far.Config.Stunned)
b,behavior=makeBoss('SwordRain');primary=tower(1,0,{Health=10000});at=start(b)
clock:Begin();advance(3);assert(hp(primary)==10000,'old match applied Sword Rain damage')
behavior.Cancel()
-- Simultaneous bosses retain their own queues and cast cancellation.
b,behavior=makeBoss('SwordThrow');primary=tower(1,0,{Health=10000})
local other,otherBehavior=makeBoss('SwordThrow',nil,nil,true)
local firstAt=start(b);start(other)
assert(b.EnemyStats.Speed.Value==0 and other.EnemyStats.Speed.Value==0)
behavior.Cancel();advance(.701)
assert(hp(primary)==9700 and #rows('Ability','SwordImpact',b)==0 and #rows('Ability','SwordImpact',other)==1)
otherBehavior.Cancel()
-- The production opener starts at eight game seconds, takes the first cast,
-- pauses with the game clock, and then rejoins the ordinary due-time queue.
b,behavior=makeBoss('all',nil,nil,nil,true);primary=tower(1,0,{Health=10000});local spawnedAt=clock.Time
advance(7.999);assert(#rows('Ability','Start',b)==0 and b.EnemyStats.Speed.Value==8)
paused(10);assert(#rows('Ability','Start',b)==0)
speed.Value=2;advance(.102)
local opening=rows('Ability','Start',b)
assert(#opening==1 and opening[1].Args[3]=='EMP' and opening[1].At-spawnedAt>=8 and opening[1].At-spawnedAt<8.101)
local openingAt=opening[1].At
advance(.499);assert(hp(primary)==10000)
advance(.102);assert(hp(primary)==9800)
advance(4.699);assert(#rows('Ability','Start',b)==1)
advance(.201);assert(rows('Ability','Start',b)[2].Args[3]=='SwordThrow','opening EMP did not return to the normal queue')
speed.Value=1
-- Opening EMP restarts the ordinary EMP cooldown instead of leaving a second overdue EMP.
b,behavior=makeBoss('EMP',nil,35,nil,true);spawnedAt=clock.Time
advance(43.999);assert(#rows('Ability','Start',b)==1)
advance(.602);local emps=rows('Ability','Start',b)
assert(#emps==2 and emps[1].Args[3]=='EMP' and emps[2].At-emps[1].At>=36.4-1e-7)
-- Low-health rage waits for the opening EMP and its recovery instead of replacing it.
b,behavior=makeBoss('none',1000000,nil,nil,true);b.EnemyStats.Health.Value=250000
advance(8.101);assert(rows('Ability','Start',b)[1].Args[3]=='EMP')
advance(5.602);assert(rows('Ability','Start',b)[2].Args[3]=='Rage')
-- Death or a new match before eight seconds cannot leave a delayed opener behind.
b,behavior=makeBoss('none',nil,nil,nil,true);advance(4);b.EnemyStats.Health.Value=0;behavior.Cancel();advance(5)
assert(#rows('Ability','Start',b)==0)
b,behavior=makeBoss('none',nil,nil,nil,true);advance(4);clock:Begin();advance(5)
assert(#rows('Ability','Start',b)==0);behavior.Cancel()
-- Fatal damage crossing multiple cash checkpoints awards each once, even before a manager pass.
b,behavior=makeBoss('none',250000)
local wallet=players:GetChildren()[1].Cash;local before=wallet.Value
b.EnemyStats.Health.Value=0;behavior.Cancel();behavior.Cancel()
assert(wallet.Value-before==7*20000)
assert(#rows('BPCurrency',nil,b)==0) -- The remote is addressed to players, not the boss.
assert(#warnings==0,table.concat(warnings,'\n'))
print('Swordmaster passed: queued/no-overlap casts, timings, splash/units, integer DPS/air exclusions, eight-second opener, EMP flags, 60s shield regen, summons, 25% rage sequence, recovery, death/match cancellation, independent stuns and cash checkpoints')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'swordmaster-abilities.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
