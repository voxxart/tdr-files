"""Execute Doombringer's real factory/queue/impacts with real task ownership and a game clock."""
from pathlib import Path
import subprocess
import tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R'
paths={
 'engine':root/'tests/fixtures/settings-engine.luau',
 'settings':base/'ReplicatedStorage/GameModules/DoombringerSettings.luau',
 'clock':base/'ServerScriptService/Simulation/MatchClock.luau',
 'tasks':base/'ServerScriptService/Simulation/TaskScope.luau',
 'scope':base/'ServerScriptService/EnemyAttacks/BossScope.luau',
 'unitDamage':base/'ServerScriptService/EnemyAttacks/Behaviors/UnitAreaDamage.luau',
 'stun':base/'ServerScriptService/TowerSystem/StunLifetime.luau',
 'boss':base/'ServerScriptService/EnemyAttacks/Bosses/Doombringer.luau',
}
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local engine=assert(loadstring(sources.engine))();local node,signal=engine.Node,engine.Signal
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
local info=node('Folder','Info',world);local speed=val(info,'GameSpeed',1);val(info,'PlrValue',2)
local mods=node('Folder','Modifiers',info);local wish=val(mods,'Death Wish',false,'BoolValue')
local wishInfo=node('Folder','DeathWishInfo',mods);val(wishInfo,'EcoDebuff',.5)
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep);node('ModuleScript','DoombringerSettings',gm)
local events=node('Folder','Events',rep);local doom=node('Folder','DoombringerEvents',events)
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
local deps={match=Match,death=death,runtime={Get=function(model) return runtime[model] end},mob={FacePart=function(enemy,part,duration) table.insert(face,{Boss=enemy,Part=part,Duration=duration,At=clock.Time}) end}}
local game={ServerScriptService={Simulation={MatchService='match',TaskScope='tasks'},EnemySystem={EnemyRuntime='runtime'},TowerSystem={StunLifetime='stun'},Main={Mob='mob',TowerDeath='death'}}}
function game:GetService(name)
 if name=='Players' then return players elseif name=='ReplicatedStorage' then return rep elseif name=='RunService' then return {Heartbeat=beat} elseif name=='TweenService' then return {} end
 error(name)
end
local env=setmetatable({game=game,workspace=world,task=native,os={clock=function() return wall end},Vector3={new=vec},
 Instance={new=function(class) return node(class,class) end},Enum={AnimationPriority={Action4=4}},
 typeof=function(v) if type(v)=='table' and v.Connected~=nil and v.Disconnect then return 'RBXScriptConnection' end;return type(v)=='table' and v.Class and 'Instance' or typeof(v) end,
 warn=function(message) table.insert(warnings,message) end,script={Parent={Parent={BossScope='scope',Behaviors={UnitAreaDamage='unitDamage'}}}}},{__index=getfenv()})
local function load(id)
 if type(id)=='table' and id.Name=='DoombringerSettings' then id='settings' end
 if deps[id] then return deps[id] end
 local fn=assert(loadstring(sources[id],id));setfenv(fn,env);deps[id]=fn();return deps[id]
end
env.require=load
local settings=load('settings');local factory=load('boss')
for name,cd in {Railgun=30,Slam=15,Minigun=38,Stomp=32,Summon=70} do assert(settings.Abilities[name].Cooldown==cd,'authored cooldown changed') end
assert(settings.Recovery==4)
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
local function makeBoss(name,maxHP)
 for _,entry in casts do if not entry.Cancelled then entry.Cancelled=true;entry.Behavior.Cancel() end end
 for _,t in towers:GetChildren() do t.Parent=nil end
 for _,u in units:GetChildren() do u.Parent=nil end
 for _,ability in settings.Order do settings.Abilities[ability].Cooldown=if ability==name or name=='all' then 1 else 1000 end
 local b=node('Model','Doombringer',mobs);local stats=node('Folder','EnemyStats',b)
 local hp=val(stats,'Health',maxHP or 52500);val(stats,'MaxHealth',maxHP or 52500);val(stats,'Speed',8);val(stats,'OrigSpeed',8)
 local root=node('Part','HumanoidRootPart',b);root.Position=vec(0,0,0);b.PrimaryPart=root
 local hit=node('Part','Hitbox',b);hit.Position=root.Position
 local missiles=node('Model','Missiles',b);local cannon=node('Part','Cannon',missiles);local start=node('Attachment','Start',cannon);start.WorldCFrame={Position=vec(0,5,0)}
 for _,sound in {'Scream','Stomp','Railgun','Slam','Rocket'} do node('Sound',sound,root) end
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
 local behavior=factory(b);behavior.Attach()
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
 while not b:GetAttribute('DoombringerAbilityActive') and clock.Time<deadline do advance(.001) end
 assert(b:GetAttribute('DoombringerAbilityActive'))
 return rows('Ability','Start',b)[1].At
end
-- Railgun: prioritize flying DPS*sell, hold/facing, late impact, full clip.
local b,behavior=makeBoss('Railgun');local ground=tower(2);local low=tower(3,0,{Flying=true,DPS=2});local primary=tower(4,0,{Flying=true,DPS=8})
local at=start(b)
assert(b.EnemyStats.Speed.Value==0 and face[#face].Part==primary.PrimaryPart and face[#face].Duration==1.35)
advance(1.228);assert(primary.Config.Health.HealthValue.Value==1000,'rail hit early')
advance(.003);assert(primary.Config.Health.HealthValue.Value==0 and ground.Config.Health.HealthValue.Value==1000)
assert(b:GetAttribute('DoombringerAbilityActive'))
advance(.12);assert(not b:GetAttribute('DoombringerAbilityActive') and b.EnemyStats.Speed.Value==8)
local ending=rows('Ability','End',b)[1];assert(math.abs(ending.At-at-1.35)<1e-7)
-- Slam: actual death at 1.19, not the old delayed particle tween finish.
b,behavior=makeBoss('Slam');primary=tower(5);at=start(b)
advance(1.188);assert(primary.Config.Health.HealthValue.Value==1000)
advance(.003);assert(primary.Config.Health.HealthValue.Value==0)
advance(.56);assert(not b:GetAttribute('DoombringerAbilityActive') and face[#face].Duration==1.75)
-- Minigun: the original 52.5 total normal damage is compressed into 0.3..3.5.
wish.Value=false;b,behavior=makeBoss('Minigun');primary=tower(5);local splash=tower(6,1);local outside=tower(5,5)
at=start(b);advance(.298);assert(primary.Config.Health.HealthValue.Value==1000)
advance(.003);assert(primary.Config.Health.HealthValue.Value==997.5)
advance(3.20);assert(primary.Config.Health.HealthValue.Value==947.5 and splash.Config.Health.HealthValue.Value==947.5 and outside.Config.Health.HealthValue.Value==1000)
assert(#rows('Ability','ChannelEnd',b)==1 and b.EnemyStats.Speed.Value==0)
advance(.32);assert(not b:GetAttribute('DoombringerAbilityActive') and b.EnemyStats.Speed.Value==8)
advance(2);assert(primary.Config.Health.HealthValue.Value==947.5,'minigun leaked damage past firing window')
wish.Value=true;b,behavior=makeBoss('Minigun');primary=tower(5);start(b);advance(3.5)
assert(math.abs(primary.Config.Health.HealthValue.Value-946.87)<1e-7)
-- Stomp: no early damage/stun; tower-owned five-second marker survives boss death.
wish.Value=false;b,behavior=makeBoss('Stomp');primary=tower(5);local cliff=tower(6,0,{Cliff=true});local flying=tower(7,0,{Flying=true});local distant=tower(300)
local function friendly(x,hp)
 local u=node('Model','Unit',units);local stats=node('Folder','EnemyStats',u)
 val(stats,'Health',hp);local hit=node('BasePart','Hitbox',u);hit.Position=vec(x,0,0)
 return u
end
local near=friendly(5,250);local weak=friendly(6,50);local far=friendly(251,250)
local cancelled=friendly(7,250)
settings.Abilities.Stomp.UnitDamage=125 -- Custom damage must never change tower damage.
at=start(b);advance(.668);assert(primary.Config.Health.HealthValue.Value==1000 and not primary.Config.Stunned)
assert(near.EnemyStats.Health.Value==250 and weak.EnemyStats.Health.Value==50,'stomp unit damage arrived before impact')
advance(.003);assert(primary.Config.Health.HealthValue.Value==990 and primary.Config.Stunned.Value==5)
assert(near.EnemyStats.Health.Value==125 and weak.EnemyStats.Health.Value==0 and far.EnemyStats.Health.Value==250)
assert(weak.Parent==units,'stomp must leave death cleanup to UnitSystem')
settings.Abilities.Stomp.UnitDamage=100
assert(cliff.Config.Health.HealthValue.Value==990 and not cliff.Config.Stunned and flying.Config.Health.HealthValue.Value==1000 and distant.Config.Health.HealthValue.Value==1000)
local marker=primary.Config.Stunned;b.EnemyStats.Health.Value=0;behavior.Cancel();casts[#casts].Cancelled=true
advance(5.01);assert(not marker.Parent,'source death stranded stomp stun')
assert(cancelled.EnemyStats.Health.Value==125,'cancelled boss leaked unit damage')
-- Summon remains mobile, sends one existing summon, and lasts 0.75 seconds.
b,behavior=makeBoss('Summon');at=start(b)
assert(b.EnemyStats.Speed.Value==8 and #rows('SummonEnemy',nil,nil)>0)
advance(.751);assert(not b:GetAttribute('DoombringerAbilityActive'))
-- Health triggers use max HP, pay each percentage once, and aggregate crossed steps.
for _,maxHP in {52500,105000,1000} do
 b,behavior=makeBoss('none',maxHP)
 local before=players:GetChildren()[1].Cash.Value
 b.EnemyStats.Health.Value=maxHP*.54
 assert(players:GetChildren()[1].Cash.Value-before==3*8750)
 b.EnemyStats.Health.Value=maxHP;b.EnemyStats.Health.Value=maxHP*.4
 assert(players:GetChildren()[1].Cash.Value-before==4*8750,'healing repeated a payout')
 b.EnemyStats.Health.Value=maxHP*.004
 assert(players:GetChildren()[1].Cash.Value-before==6*8750)
 local currency=#rows('BPCurrency');b.EnemyStats.Health.Value=maxHP*.003;assert(#rows('BPCurrency')==currency)
end
-- Rage queues, stops movement, impacts at .42, kills 25%, and changes speed only once.
b,behavior=makeBoss('none');for i=1,20 do tower(i) end
b.EnemyStats.Health.Value=b.EnemyStats.MaxHealth.Value*.3
advance(.001);at=rows('Ability','Start',b)[1].At
assert(b:GetAttribute('DoombringerCurrentAbility')=='Scream' and b.EnemyStats.Speed.Value==0)
advance(.418);assert(#rows('Ability','Impact',b)==0 and b.EnemyStats.OrigSpeed.Value==8)
advance(.003)
assert(b.EnemyStats.OrigSpeed.Value==10.4 and b.EnemyStats.Speed.Value==0)
local strike=rows('LightningImpactFX','DoombringerStrikes')[#rows('LightningImpactFX','DoombringerStrikes')]
assert(#strike.Args[2]==5,'rage must use Reaper lightning for its quarter of towers')
advance(1.46);assert(b.EnemyStats.Speed.Value==10.4 and not b:GetAttribute('DoombringerAbilityActive'))
b.EnemyStats.Health.Value=b.EnemyStats.MaxHealth.Value*.5;b.EnemyStats.Health.Value=b.EnemyStats.MaxHealth.Value*.2;advance(5)
assert(#rows('Ability','Start',b)==2 and rows('Ability','Start',b)[2].Args[3]=='Summon' and b.EnemyStats.OrigSpeed.Value==10.4,'rage repeated or forced summon was skipped')
-- FIFO regular queue plus priority rage, full recovery, cooldown after completion.
b,behavior=makeBoss('all');for i=1,30 do tower(i) end
at=start(b);advance(.2);b.EnemyStats.Health.Value=b.EnemyStats.MaxHealth.Value*.3
advance(75)
local starts=rows('Ability','Start',b);local ends=rows('Ability','End',b)
assert(starts[1].Args[3]=='Railgun' and starts[2].Args[3]=='Scream' and starts[3].Args[3]=='Summon')
for i=2,#starts do assert(starts[i].At>=ends[i-1].At+settings.Recovery-1e-7,'abilities overlapped or skipped recovery') end
-- Pause and variable game speed keep animation/impact clocks aligned.
b,behavior=makeBoss('Railgun');primary=tower(5);at=start(b);advance(.5)
local track=tracked[#tracked];assert(track.Speed==2)
speed.Value=0;paused(10);assert(track.Speed==0 and primary.Config.Health.HealthValue.Value==1000)
speed.Value=1.5;assert(track.Speed==3);advance(.727);assert(primary.Config.Health.HealthValue.Value==1000)
advance(.003);assert(primary.Config.Health.HealthValue.Value==0)
-- Cancellation during windup commits neither impact nor lingering FX ownership.
speed.Value=1;b,behavior=makeBoss('Railgun');primary=tower(5);start(b);advance(.5)
behavior.Cancel();casts[#casts].Cancelled=true;advance(5)
assert(primary.Config.Health.HealthValue.Value==1000 and not b:GetAttribute('DoombringerAbilityActive') and b.EnemyStats.Speed.Value==8)


-- Rage fear + eight staggered cannon launches, each with authoritative AOE/stun.
do
 wish.Value=false
 b,behavior=makeBoss('none')
 for i=1,20 do tower(i*20) end
 b.EnemyStats.Health.Value=b.EnemyStats.MaxHealth.Value*.3
 advance(.001);local began=rows('Ability','Start',b)[1].At
 advance(.418)
 for _,t in towers:GetChildren() do assert(not t.Config.Stunned,'scream stunned before impact') end
 advance(.003)
 local survivors=0
 for _,t in towers:GetChildren() do
  if t.Config.Health.HealthValue.Value>0 then survivors+=1;assert(t.Config.Stunned.Value==5) end
 end
 assert(survivors==15)
 advance(.561)
 local launches=rows('Ability','MissileLaunch',b)
 assert(#launches==8 and b.HumanoidRootPart.Rocket.PlayCalls==8,'rage must fire exactly eight rockets with its Rocket sound')
 local lastArrival=0;local firstPosition=launches[1].Args[4].To;local firstCount=0
 for i,entry in launches do
  local data=entry.Args[4]
  assert(data.Id==i and data.From.Y==5 and data.Duration>=3 and data.Duration<=4)
  assert(math.abs(entry.At-began-.42-(i-1)*.08)<1e-7,'launch stagger drifted from the scream impact')
  lastArrival=math.max(lastArrival,entry.At+data.Duration)
  if (data.To-firstPosition).Magnitude<1e-7 then firstCount+=1 end
 end
 local edge=tower(firstPosition.X+5,firstPosition.Z,{Flying=true})
 local outside=tower(firstPosition.X+5.01,firstPosition.Z)
 local beforeHP=0;for _,t in towers:GetChildren() do beforeHP+=t.Config.Health.HealthValue.Value end
 advance(1.9)
 assert(#rows('Ability','MissileImpact',b)==0 and b.EnemyStats.Speed.Value==10.4,'missiles impacted early or extended the scream movement hold')
 speed.Value=0;paused(10);assert(#rows('Ability','MissileImpact',b)==0,'pause advanced missile damage')
 speed.Value=1.5;advance(lastArrival-clock.Time+.001)
 local hits=rows('Ability','MissileImpact',b);assert(#hits==8)
 local afterHP=0;for _,t in towers:GetChildren() do afterHP+=t.Config.Health.HealthValue.Value end
 assert(beforeHP-afterHP==(8+firstCount)*80,'missile damage was not 80 per explosion inside its AOE')
 assert(edge.Config.Health.HealthValue.Value==1000-firstCount*80 and edge.Config.Stunned.Value==3,'5-stud edge did not receive damage/stun')
 assert(outside.Config.Health.HealthValue.Value==1000 and not outside.Config.Stunned,'blast exceeded its five-stud radius')
 for _,entry in hits do
  local data=entry.Args[4];local launch=launches[data.Id]
  assert(data.Radius==5 and (data.Position-launch.Args[4].To).Magnitude<1e-7 and entry.At>=launch.At+launch.Args[4].Duration-1e-7)
 end
 advance(began+6.8-clock.Time)
 local starts=rows('Ability','Start',b)
 assert(starts[2].Args[3]=='Summon' and starts[2].At>=lastArrival,'Summon did not follow the completed rocket raid')
 speed.Value=1
 -- Cancel in flight: no delayed explosions; fear markers still expire independently.
 b,behavior=makeBoss('none');for i=1,12 do tower(i*20) end
 b.EnemyStats.Health.Value=b.EnemyStats.MaxHealth.Value*.3;advance(1.1)
 assert(#rows('Ability','MissileLaunch',b)==8)
 b.EnemyStats.Health.Value=0;behavior.Cancel();casts[#casts].Cancelled=true
 assert(#rows('Ability','MissileClear',b)==1)
 advance(10);assert(#rows('Ability','MissileImpact',b)==0,"dead caster's rockets applied late damage")
 for _,t in towers:GetChildren() do assert(not t.Config.Stunned,'caster death stranded scream stun') end
end
-- Per-ability cooldown starts at completion, independently of the global recovery.
b,behavior=makeBoss('Slam');primary=tower(5);local spare=tower(6)
settings.Abilities.Slam.Cooldown=10
at=start(b);advance(1.751)
local completed=rows('Ability','End',b)[1].At
advance(9.99);assert(#rows('Ability','Start',b)==1,'cooldown incorrectly began at cast start')
advance(.2);assert(rows('Ability','Start',b)[2].At>=completed+10-1e-7)
-- A sold target cannot receive a late hit; the animation still finishes its full duration.
b,behavior=makeBoss('Railgun');primary=tower(5);at=start(b);advance(.5);primary.Parent=nil
advance(1);assert(primary.Config.Health.HealthValue.Value==1000 and not b:GetAttribute('DoombringerAbilityActive'))
-- A fatal health drop claims every remaining step once, including the near-defeat drop.
b,behavior=makeBoss('none',10000)
local beforeCash=players:GetChildren()[1].Cash.Value;local beforeCurrency=#rows('BPCurrency')
b.EnemyStats.Health.Value=0;behavior.Cancel();casts[#casts].Cancelled=true
assert(players:GetChildren()[1].Cash.Value-beforeCash==6*8750 and #rows('BPCurrency')-beforeCurrency==2)
-- Death Wish retains the original payout formula and 33% rage selection.
wish.Value=true;b,behavior=makeBoss('none',10000);for i=1,20 do tower(i) end
beforeCash=players:GetChildren()[1].Cash.Value;b.EnemyStats.Health.Value=3000
assert(players:GetChildren()[1].Cash.Value-beforeCash==4*4375)
advance(.001);local screamStart=rows('Ability','Start',b)[1].At
advance(.271)
local burst=rows('LightningImpactFX','DoombringerStrikes')[#rows('LightningImpactFX','DoombringerStrikes')]
assert(#burst.Args[2]==6 and math.abs(burst.At-screamStart-.27)<1e-7,'bolt buildup should precede the .42-second rage impact')
advance(.15);assert(b.EnemyStats.OrigSpeed.Value==10.4)
wish.Value=false
assert(#warnings==0,table.concat(warnings,'\n'))
-- Malformed optional assets cannot strand movement, lock the queue or overlap tracks.
b,behavior=makeBoss('Railgun');primary=tower(5);b.Animations:Destroy();at=start(b)
advance(1.351)
assert(primary.Config.Health.HealthValue.Value==0 and not b:GetAttribute('DoombringerAbilityActive') and b.EnemyStats.Speed.Value==8 and #warnings==1)
b,behavior=makeBoss('Slam');primary=tower(5)
rawset(b.HumanoidRootPart.Slam,'Play',function() error('broken sound asset') end)
at=start(b);advance(1.191)
assert(not b:GetAttribute('DoombringerAbilityActive') and b.EnemyStats.Speed.Value==8 and #warnings==2,'failed effect did not release cast ownership')
print('Doombringer passed: complete production queue/animations/task ownership; exact impacts/full durations, minigun totals/cone/window, percentage rewards/rage, priority/FIFO/recovery, pause/speed, cancellation and source-independent stun expiry')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
