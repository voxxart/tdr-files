"""Execute actual Freeze attacks, resistance, match/action clocks and boss task ownership."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = root / 'Tower Defense R'
paths = {
    'engine': root / 'tests/fixtures/settings-engine.luau',
    'freeze': base / 'ServerScriptService/EnemySystem/EnemyFreeze.luau',
    'runtime': base / 'ServerScriptService/EnemySystem/EnemyRuntime.luau',
    'effects': base / 'ServerScriptService/EnemySystem/EnemyEffects.luau',
    'flags': base / 'ServerScriptService/EnemySystem/EnemyFlags.luau',
    'resistance': base / 'ReplicatedStorage/GameModules/EnemyResistance.luau',
    'clock': base / 'ServerScriptService/Simulation/MatchClock.luau',
    'actions': base / 'ServerScriptService/Simulation/EnemyActionClock.luau',
    'match': base / 'ServerScriptService/Simulation/MatchService.luau',
    'primary': base / 'ServerScriptService/TowerSystem/PrimaryAttack.luau',
    'directDamage': base / 'ServerScriptService/TowerSystem/DirectDamage.luau',
    'directAttack': base / 'ServerScriptService/EnemyAttacks/Behaviors/DirectTowerAttack.luau',
    'scope': base / 'ServerScriptService/EnemyAttacks/BossScope.luau',
    'tasks': base / 'ServerScriptService/Simulation/TaskScope.luau',
    'scheduler': base / 'ServerScriptService/Simulation/AttackScheduler.luau',
}
code = 'local sources={}\n' + ''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code += r'''
local engine=assert(loadstring(sources.engine))();local node,signal=engine.Node,engine.Signal
local world=node('Workspace');local info=node('Folder','Info',world)
local function value(parent,name,v,class) local n=node(class or 'NumberValue',name,parent);n.Value=v;return n end
local speed=value(info,'GameSpeed',1);local running=value(info,'GameRunning',true,'BoolValue');value(info,'Message','','StringValue')
local mobs=node('Folder','Mobs',world);local towers=node('Folder','Towers',world)
local mods=node('Folder','Modifiers',info);value(mods,'Death Wish',false,'BoolValue')
local beat=signal();function beat:Wait() coroutine.yield() end
local jobs={};local warnings={};local match,Freeze,Runtime,scheduler
local function resume(thread)
 local ok,err=coroutine.resume(thread);assert(ok,err)
end
local native={}
function native.spawn(fn,...)
 local args=table.pack(...)
 local thread=if type(fn)=='thread' then fn else coroutine.create(function() fn(table.unpack(args,1,args.n)) end)
 table.insert(jobs,thread);resume(thread);return thread
end
function native.cancel(thread) coroutine.close(thread) end
local function advance(dt)
 beat:Fire(dt)
 if Freeze and Runtime then for _,r in Runtime.GetActiveList() do Freeze.Update(r,match.Now()) end end
 if scheduler then scheduler:Step() end
 for _,thread in table.clone(jobs) do if coroutine.status(thread)=='suspended' then resume(thread) end end
 for i=#jobs,1,-1 do if coroutine.status(jobs[i])=='dead' then table.remove(jobs,i) end end
end
local rep=node('Folder');local gm=node('Folder','GameModules',rep)
for name,key in {EnemyResistance='resistance',CombatProfiles='profiles',EnemyData='data'} do node('ModuleScript',name,gm).Key=key end
local events=node('Folder','Events',rep);local animated=0
local animate=node('RemoteEvent','AnimateEnemy',events);function animate:FireAllClients() animated+=1 end
local nearest
local dependencies={
 rewards={Begin=function() end},profiles={Resolve=function() return 'Bullet' end},
 data={Flags={Invincible=4,NoStun=64},Settings={}},
 amount={Flat=function(n) return n end},targeting={Find=function() return nearest end,Valid=function(t) return t.Parent~=nil end},
 damage={Apply=function(t,n) t.Config.Health.HealthValue.Value-=n end},stun={Apply=function() end},mob={FacePart=function() end},death={KillTower=function() end},
}
local server={Simulation={MatchService='match',EnemyActionClock='actions',TaskScope='tasks',DamageAmount='amount'},
 EnemySystem={EnemyRuntime='runtime',EnemyEffects='effects'},TowerSystem={StunLifetime='stun'},Main={Mob='mob',TowerDeath='death'}}
local game={ServerScriptService=server,ReplicatedStorage=rep}
function game:GetService(name) return if name=='RunService' then {Heartbeat=beat} elseif name=='ReplicatedStorage' then rep else error(name) end
local parents={
 match={MatchClock='clock',MatchRewards='rewards',EnemyActionClock='actions'},
 effects={WaitForChild=function(_,key) return if key=='EnemyFlags' then 'flags' elseif key=='EnemyFreeze' then 'freeze' else error(key) end},
 primary={DirectDamage='directDamage'},
 directAttack={TowerDamage='damage',Parent={Targeting={NearestTower='targeting'}}},
}
local function load(id)
 if type(id)=='table' then id=id.Key end
 if dependencies[id] then return dependencies[id] end
 local fn=assert(loadstring(assert(sources[id],id),id))
 local env=setmetatable({game=game,workspace=world,script={Parent=parents[id]},task=native,require=load,
 Random={new=function() return {NextNumber=function(_,a) return a end} end},
 typeof=function(v) return type(v)=='table' and v.Class and 'Instance' or typeof(v) end,
 warn=function(err) table.insert(warnings,err) end},{__index=getfenv()})
 setfenv(fn,env);dependencies[id]=fn();return dependencies[id]
end
match=load('match');Freeze=load('freeze');Runtime=load('runtime')
local Effects=load('effects');local Resistance=load('resistance');local Primary=load('primary');local Scheduler=load('scheduler')
local function enemy(hp)
 local m=node('Model','Enemy',mobs);local stats=node('Folder','EnemyStats',m)
 local health=value(stats,'Health',hp);local maximum=value(stats,'MaxHealth',hp)
 local r=Runtime.Create(m,{MaxHealth=hp,Health=hp,Stats=stats,HealthValue=health,MaxHealthValue=maximum,Speed=10})
 r.MatchGeneration=match.Capture();return m,r
end
local function near(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' != '..tostring(b)) end
local m,r=enemy(10000)
assert(Freeze.Threshold(r)==5000)
for i=1,499 do assert(Effects.ApplyFreeze(r,10));assert(not r.Frozen) end
assert(r.FreezeAmount==4990);near(Freeze.SpeedMultiplier(r),.002)
Effects.ApplyFreeze(r,10);assert(r.Frozen and r.FreezeAmount==5000 and m:GetAttribute('Frozen'))
assert(Freeze.SpeedMultiplier(r)==0)
advance(2.5);assert(r.FreezeAmount==5000)
advance(.003);assert(r.Frozen and r.FreezeAmount==5000)
advance(.001);assert(not r.Frozen and r.FreezeAmount==4999 and not m:GetAttribute('Frozen'))
near(Freeze.SpeedMultiplier(r),.0002)
assert(m:GetAttribute('FreezeCoated'),'ice coating must remain while partial freeze melts')
advance(.996);assert(r.FreezeAmount==4750 and not r.Frozen)
Effects.ApplyFreeze(r,100000);assert(r.Frozen and r.FreezeAmount==5000,'hits can refill and refreeze at the capped threshold')
advance(2.5);assert(r.FreezeAmount==5000,'further hits postpone thawing')
advance(1);assert(r.FreezeAmount==4750 and not r.Frozen)
advance(19);assert(r.FreezeAmount==0 and not m:GetAttribute('FreezeCoated'))
near(Freeze.SpeedMultiplier(r),1)
-- Reaching zero clears the fast-thaw latch; the next cycle starts at 2%.
assert(not r.FreezeCoated)
-- Normal thaw removes 2% of the threshold, not 2% of remaining buildup or health.
Effects.ApplyFreeze(r,500);near(Freeze.SpeedMultiplier(r),.9)
advance(2.5);assert(r.FreezeAmount==500)
advance(1);assert(r.FreezeAmount==400);near(Freeze.SpeedMultiplier(r),.92)
advance(4);assert(r.FreezeAmount==0)
-- New partial hits and refreezing cannot reset a fast-thaw cycle back to 2%.
local _,cycle=enemy(10000)
Effects.ApplyFreeze(cycle,5000);advance(2.5);advance(1)
assert(cycle.FreezeAmount==4750 and not cycle.Frozen and cycle.FreezeCoated)
Effects.ApplyFreeze(cycle,10);advance(2.5);advance(1)
assert(cycle.FreezeAmount==4510,'partial refill downgraded fast thaw')
Effects.ApplyFreeze(cycle,10000);advance(2.5);advance(20)
assert(cycle.FreezeAmount==0 and not cycle.FreezeCoated)
Effects.ApplyFreeze(cycle,1000);advance(2.5);advance(1)
assert(cycle.FreezeAmount==900 and not cycle.FreezeCoated,'new buildup after zero must thaw at 2%')
-- Floor fractional loss with a carry: small enemies still thaw and frame rate cannot change the result.
local _,small=enemy(10);Effects.ApplyFreeze(small,1)
advance(2.5)
for _=1,59 do advance(1/60) end
assert(small.FreezeAmount==1)
advance(1/60);assert(small.FreezeAmount==1)
advance(9);assert(small.FreezeAmount==0,'sub-unit rates must eventually accumulate a whole point')
local _,fine=enemy(10000);local _,coarse=enemy(10000)
Effects.ApplyFreeze(fine,1000);Effects.ApplyFreeze(coarse,1000)
local now=match.Now();for i=1,1200 do Freeze.Update(fine,now+i/60) end
Freeze.Update(coarse,now+20);assert(fine.FreezeAmount==coarse.FreezeAmount and coarse.FreezeAmount==0)
-- Frozen-to-slow transitions must be independent of update rate, including fractional thresholds.
for _,hp in {1,10,10000} do
 local _,fine=enemy(hp);local _,coarse=enemy(hp)
 Effects.ApplyFreeze(fine,hp);Effects.ApplyFreeze(coarse,hp)
 local now=match.Now()
 for i=1,600 do Freeze.Update(fine,now+i/60) end
 Freeze.Update(coarse,now+10)
 assert(fine.Frozen==coarse.Frozen and fine.FreezeAmount==coarse.FreezeAmount)
 near(fine.FreezePausedTotal,coarse.FreezePausedTotal)
end
-- Enemy resistance is independent of stun/armor, live-authored and applied once.
local _,resistant=enemy(10000);local stats=resistant.Stats
local marker=value(stats,'NoFreeze',true,'BoolValue');local tier=value(stats,'FreezeValue',1,'IntValue')
for i,amount in {80,60,40,20,1,0} do
 resistant.FreezeAmount=0;tier.Value=i
 assert(Effects.ApplyFreeze(resistant,100)==(i<6));near(resistant.FreezeAmount,amount)
end
tier:Destroy();assert(not Effects.ApplyFreeze(resistant,100),'legacy NoFreeze without a tier is full immunity')
marker.Value=false;assert(Effects.ApplyFreeze(resistant,100));near(resistant.FreezeAmount,100)
local noStun=value(stats,'NoStun',true,'BoolValue');value(stats,'StunValue',6,'IntValue')
assert(Effects.ApplyFreeze(resistant,100),'stun immunity must not imply freeze immunity')
local inv=value(stats,'Invincible',true,'BoolValue');local before=resistant.FreezeAmount
assert(not Effects.ApplyFreeze(resistant,100) and resistant.FreezeAmount==before);inv:Destroy()
for _,amount in {0,-1,math.huge,0/0} do assert(not Effects.ApplyFreeze(resistant,amount)) end
resistant.Dead=true;assert(not Effects.ApplyFreeze(resistant,100));resistant.Dead=false
resistant.Cleaned=true;assert(not Effects.ApplyFreeze(resistant,100));resistant.Cleaned=false
-- Actual primary attacks, including burst reentry, add freeze and retain ordinary damage/ammo/animation.
local shooter=node('Model','FreezeTower',towers);local config=node('Folder','Config',shooter)
value(config,'Damage',0);value(config,'Range',20);local ammo=value(config,'CurrentAmmo',1000)
local freezeStats=node('Folder','FreezeStats',config);local amount=value(freezeStats,'FreezeAmount',10,'IntValue')
local tm,tr=enemy(10000);local shots=0
local tower={Ammo=function() return true end,FaceTarget=function() end}
local attack=Primary.new({Tower=tower,Towers={[shooter]={MatchGeneration=match.Capture()}},Info=info,
 IsCorrupted=function() return false end,Effects={},MobsFolder=mobs,GetPlayers=function() return {} end,
 Animate={FireAllClients=function() shots+=1 end}})
for _=1,500 do attack(shooter,nil,config,tm) end
assert(tr.Frozen and tr.FreezeAmount==5000 and tr.HealthValue.Value==10000 and ammo.Value==500 and shots==500)
amount:Destroy();amount=value(freezeStats,'FreezeAmount',.5,'NumberValue')
local other,ort=enemy(10000);attack(shooter,nil,config,other);near(ort.FreezeAmount,.5)
config.Damage.Value=10;attack(shooter,nil,config,other)
assert(ort.HealthValue.Value==9990 and ort.FreezeAmount==1,'freeze is additional to authored HP damage')
config.Damage.Value=0;local previous=ort.FreezeAmount;ammo.Value=500
config.Parent=nil;attack(shooter,nil,config,other);assert(ort.FreezeAmount==previous and ammo.Value==500);config.Parent=shooter
local stun=value(config,'Stunned',2);attack(shooter,nil,config,other);assert(ort.FreezeAmount==previous);stun:Destroy()
ort.HealthValue.Value=0;attack(shooter,nil,config,other);assert(ort.FreezeAmount==previous)
-- Per-enemy action time freezes a real Marauder-style windup without pausing the match or another caster.
local attacker,ar=enemy(10000);local actions=match.ForEnemy(attacker);assert(actions==match.ForEnemy(attacker),'reuse the runtime clock')
local victim=node('Model','Victim',towers);nearest=victim;local cfg=node('Folder','Config',victim)
value(node('Folder','Health',cfg),'HealthValue',1000)
local rawSpeed=value(ar.Stats,'Speed',10);value(ar.Stats,'OrigSpeed',10)
local direct=load('directAttack').new(attacker,{Range=20,Damage=300,ImpactDelay=2,Hold=4.15,MinCooldown=1,MaxCooldown=1})
local start=actions.Now()
native.spawn(function() direct.Run(function() return attacker.Parent~=nil and not ar.Dead end) end)
advance(1);assert(victim.Config.Health.HealthValue.Value==1000)
Effects.ApplyFreeze(ar,5000);local paused=actions.Now();local global=match.Now()
advance(2.5);near(actions.Now(),paused);near(match.Now(),global+2.5);assert(rawSpeed.Value==0)
assert(victim.Config.Health.HealthValue.Value==1000,'a frozen windup must not deliver damage')
advance(.004);assert(not ar.Frozen);near(actions.Now(),paused)
advance(.99);assert(victim.Config.Health.HealthValue.Value==1000)
advance(.01);assert(victim.Config.Health.HealthValue.Value==700)
advance(2.15);assert(rawSpeed.Value==10);near(actions.Now()-start,4.15)
-- Task ownership uses the same paused clock and retains cancellation/death guards.
local Scope=load('scope');local scopedEnemy,sr=enemy(10000);local scope=Scope.new(scopedEnemy)
local bossTrack=node('AnimationTrack','Ability')
bossTrack.Speed=2.5;bossTrack.TimePosition=.75
function bossTrack:AdjustSpeed(v) self.Speed=v end
function bossTrack:Stop() end
scope:Own(bossTrack)
local hits=0;scope.Task.delay(2,function() hits+=1 end)
advance(1);Effects.ApplyFreeze(sr,5000);assert(bossTrack.Speed==0 and bossTrack.TimePosition==.75)
advance(2.5);assert(hits==0 and bossTrack.Speed==0)
advance(.004);assert(bossTrack.Speed==2.5 and bossTrack.TimePosition==.75)
advance(1);assert(hits==1)
scope.Task.delay(1,function() hits+=100 end);scope:Cancel();advance(2);assert(hits==1)
local doomed,dr=enemy(10000);local doomedScope=Scope.new(doomed)
doomedScope.Task.delay(1,function() hits+=100 end);dr.Dead=true;advance(2);assert(hits==1);doomedScope:Cancel()
-- Frozen actors keep their scheduler entry and wait out their own cooldown.
local scheduled,schRuntime=enemy(10000);local runs=0
scheduler=Scheduler.new({Now=function(e) return match.ForEnemy(e).Now() end,IsCurrent=match.IsCurrent,
 Alive=function(e) local rr=Runtime.Get(e);return rr and not rr.Dead end,
 CanAct=function(e) return not Runtime.Get(e).Frozen end,Dispatch=native.spawn,Report=error})
scheduler:Add(scheduled,match.Capture(),{Cooldown=function() return 2 end,Run=function() runs+=1 end})
advance(1);Effects.ApplyFreeze(schRuntime,5000);advance(2.5);assert(runs==0);advance(.004);assert(runs==0)
advance(.99);assert(runs==0);advance(.01);assert(runs==1)
-- Whole-match pause stops thaw, waiters and cooldowns; accelerated time scales each once.
Effects.ApplyFreeze(schRuntime,5000);local old=schRuntime.FreezeAmount;speed.Value=0
advance(100);assert(schRuntime.FreezeAmount==old and runs==1)
speed.Value=2;advance(1.25);assert(schRuntime.FreezeAmount==5000)
advance(.5);assert(schRuntime.FreezeAmount==4750 and not schRuntime.Frozen)
-- Late hits cannot cross generations; all waits and scope tasks stop at match end.
local finish=hits;scope=Scope.new(scheduled);scope.Task.delay(1,function() hits+=100 end)
running.Value=false;advance(1);assert(hits==finish)
scope:Cancel();assert(#warnings==0,'freeze caused a scoped task error')
print('Freeze system passed: 500-shot threshold, scaling, 2%/5% floor thaw, resistance, primary attacks, damage/ammo, real MatchService clocks, frozen windups/summon timing, cancellation, scheduler, timescale and match end')
'''
with tempfile.TemporaryDirectory() as directory:
    path = Path(directory) / 'freeze-system.luau'
    path.write_text(code)
    subprocess.run(['/workspace/tools/luau-0.745/luau', str(path)], check=True, cwd=root)
