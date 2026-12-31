"""Exercise real flame targeting/attacks, cone detection, and client loop cleanup."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = root / 'Tower Defense R'
paths = {
    'resistance': 'ReplicatedStorage/GameModules/EnemyResistance.luau',
    'direct': 'ServerScriptService/TowerSystem/DirectDamage.luau',
    'targeting': 'ServerScriptService/TowerSystem/Targeting.luau',
    'policy': 'ServerScriptService/Simulation/TargetPolicy.luau',
    'index': 'ServerScriptService/Simulation/SpatialIndex.luau',
    'primary': 'ServerScriptService/TowerSystem/PrimaryAttack.luau',
    'presentation': 'ReplicatedStorage/GameModules/FlamethrowerPresentation.luau',
}
sources = {key: (base / path).read_text() for key, path in paths.items()}
server = (base / 'ServerScriptService/Main/TowerServer.luau').read_text()
sources['cone'] = server[server.index('function tower.Flamethrower('):server.index('\nfunction tower.AOE(')]
animations = (base / 'StarterPlayer/StarterPlayerScripts/Animations.client.luau').read_text()
start = animations.index('local function visualTowerEffect(')
sources['visual'] = animations[start:animations.index('\n\n\n--------------------------------------------------------------------', start)]
code = 'local sources={}\n' + ''.join(f'sources.{key}=[====[{value}]====]\n' for key, value in sources.items())
code += 'local engineSource=[====[' + (root / 'tests/fixtures/settings-engine.luau').read_text() + ']====]\n'
code += r'''
local engine=assert(loadstring(engineSource))();local node,signal=engine.Node,engine.Signal
local vec
local vector={}
vector.__index=function(v,key)
 if key=='Magnitude' then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
 if key=='Unit' then local m=v.Magnitude;return vec(v.X/m,v.Y/m,v.Z/m) end
 if key=='Dot' then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
end
vector.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},vector) end
local world=node('Workspace');local mobs=node('Folder','Mobs',world);local towers=node('Folder','Towers',world)
local heartbeat=signal();local now=10;local active={};local byModel={}
local Match={Now=function() return now end,Capture=function() return 1 end,IsCurrent=function() return true end}
local Runtime={GetActiveList=function() return active end,Get=function(model) return byModel[model] end}
local script={Parent={DirectDamage='direct'}}
local game={ReplicatedStorage={GameModules={EnemyResistance='resistance',CombatProfiles='profiles',WaitForChild=function(self,key) return self[key] end}},ServerScriptService={EnemySystem={EnemyRuntime='runtime',EnemyEffects='enemyEffects'},Simulation={SpatialIndex='index',TargetPolicy='policy',MatchService='match'}}}
function game:GetService(name) assert(name=='RunService');return {Heartbeat=heartbeat} end
local loaded={enemyEffects={ApplyFreeze=function() error("unexpected freeze") end},runtime=Runtime,match=Match,profiles={Resolve=function() return 'Fire' end}}
local env=setmetatable({game=game,workspace=world,script=script,os={clock=function() return now end},task={spawn=function(fn) fn() end}},{__index=getfenv()})
local function load(key)
 if loaded[key] then return loaded[key] end
 local fn=assert(loadstring(sources[key]));setfenv(fn,env);local value=fn();loaded[key]=value;return value
end
env.require=load
local function value(parent,name,v) local o=node('NumberValue',name,parent);o.Value=v;return o end
local function enemy(name,position,alpha,hp)
 local m=node('Model',name,mobs);local stats=node('Folder','EnemyStats',m)
 local health=value(stats,'Health',hp);local hit=node('Part','Hitbox',m);hit.Position=vec(position,0,0)
 local effects=node('Folder','Effects',m);local burn=value(effects,'BurnTime',0)
 local r={Model=m,Stats=stats,HealthValue=health,MaxHealth=hp,Hitbox=hit,Alpha=alpha,BurnUntil=0,LegacyBurn=burn}
 table.insert(active,r);byModel[m]=r;return m,r
end
local model=node('Model','Flamethrower',towers);local config=node('Folder','Config',model)
value(config,'Flamethrower',true);value(config,'Range',20);value(config,'Damage',1)
value(config,'BurnTime',5);value(config,'FireDamage',2);value(config,'TotalDamage',0)
value(config,'TargetMode','First')
local root=node('Part','HumanoidRootPart',model);root.Position=vec(0,0,0)
local a,ra=enemy('A',9,.9,100)
local b,rb=enemy('B',6,.6,200)
local c,rc=enemy('C',3,.3,300)
local targeting=load('targeting')
ra.BurnUntil=20
for mode,expected in {First=b,Last=c,Near=c,Strong=c,Weak=b} do
 assert(targeting.Find(model,20,mode)==expected,'unburned preference with '..mode)
end
rb.BurnUntil=20;rc.BurnUntil=20
assert(targeting.Find(model,20,'First')==a and targeting.Find(model,20,'Near')==c,'all burning falls back to target mode')
ra.BurnUntil=9
assert(targeting.Find(model,20,'Near')==a,'expired burn becomes preferred')
ra.LegacyBurn.Value=2
assert(targeting.Find(model,20,'Near')==c,'pending burn request counts before simulation clears it')
rb.BurnUntil=0;ra.LegacyBurn.Value=0;ra.BurnUntil=20
local hidden=value(b.EnemyStats,'Hidden',true)
assert(targeting.Find(model,20,'First')==a,'undetectable unburned targets are skipped')
local detection=value(config,'HiddenDetection',true)
assert(targeting.Find(model,20,'First')==b)
hidden:Destroy();detection:Destroy()
local flying=value(b.EnemyStats,'Flying',true)
assert(targeting.Find(model,20,'First')==a);flying:Destroy()
local lead=value(b.EnemyStats,'Lead',true)
assert(targeting.Find(model,20,'First')==a)
value(config,'LeadDetection',true);assert(targeting.Find(model,20,'First')==b);lead:Destroy()
local invincible=value(b.EnemyStats,'Invincible',true)
assert(targeting.Find(model,20,'First')==a);invincible:Destroy()
local aggro=value(a.EnemyStats,'Aggro',true)
assert(targeting.Find(model,20,'Near')==a,'forced aggro still wins');aggro:Destroy()
config.Flamethrower:Destroy()
assert(targeting.Find(model,20,'First')==a,'ordinary towers retain normal targeting')
value(config,'Flamethrower',true)

-- Execute attacks with the scheduler's already-selected target override.
for _,r in active do r.BurnUntil=0;r.LegacyBurn.Value=0 end
local tower={};local facing;local burned={};local packets={};local towerDataLocal={[model]={}}
function tower.FindTarget(m,r,mode) return targeting.Find(m,r,mode) end
function tower.Ammo() return true end
function tower.FaceTarget(_,target) facing=target end
function tower.Flamethrower() assert(facing==towerDataLocal[model].lastPrimaryTarget,'cone faces the new target before damage') end
function tower.Fire(_,target) target.Effects.BurnTime.Value=5;table.insert(burned,target) end
function tower.Slowdown() end
env.towerData=towerDataLocal
local event={FireAllClients=function(_,...) table.insert(packets,table.pack(...)) end}
local primary=load('primary').new({Tower=tower,Towers=towerDataLocal,IsCorrupted=function() return false end,
 Info=node('Folder'),MobsFolder=mobs,Effects=event,Animate=event,GetPlayers=function() return {} end})
for i=1,4 do primary(model,nil,config,targeting.Find(model,20,'First')) end
assert(burned[1]==a and burned[2]==b and burned[3]==c and burned[4]==a,'spread then repeat normally')
local stun=value(config,'Stunned',true);primary(model,nil,config,a);assert(#burned==4);stun:Destroy()
rb.HealthValue.Value=0;rc.HealthValue.Value=0
assert(targeting.Find(model,20,'First')==a,'single burning detectable enemy stays targeted')
ra.HealthValue.Value=0;assert(not targeting.Find(model,20,'First'));ra.HealthValue.Value=100

-- Actual cone function must not hit undetectable enemies adjacent to a valid target.
local weapon=node('Model','Weapon',model);local handle=node('Part','Handle',weapon)
local attachment=node('Attachment','Fire',handle);attachment.WorldPosition=vec(0,0,0);attachment.WorldCFrame={LookVector=vec(1,0,0)}
local leadMob=enemy('Lead',5,.2,100);value(leadMob.EnemyStats,'Lead',true)
local hiddenMob=enemy('Hidden',5,.2,100);value(hiddenMob.EnemyStats,'Hidden',true)
local flyingMob=enemy('Flying',5,.2,100);value(flyingMob.EnemyStats,'Flying',true)
config.LeadDetection:Destroy()
env.DirectDamage=load('direct');env.tower=tower;env.MobsFolder=mobs;env.CachedPlayers={};env.math_round=math.round;env.math_clamp=math.clamp;env.math_min=math.min;env.math_max=math.max
local cone=assert(loadstring(sources.cone));setfenv(cone,env);cone()
tower.Flamethrower(model,{a,leadMob,hiddenMob,flyingMob})
assert(ra.HealthValue.Value==99 and leadMob.EnemyStats.Health.Value==100 and hiddenMob.EnemyStats.Health.Value==100 and flyingMob.EnemyStats.Health.Value==100)


-- A cone damages lower armor tiers, with full LeadDetection bypass.
config.Damage.Value=500
local armor=node('IntValue','ArmorValue',leadMob.EnemyStats)
for tier,expected in {400,300,200,100,5,0} do
 armor.Value=tier;leadMob.EnemyStats.Health.Value=1000
 tower.Flamethrower(model,{leadMob})
 assert(leadMob.EnemyStats.Health.Value==1000-expected,'flame cone armor tier '..tier)
 local detection=value(config,'LeadDetection',true);leadMob.EnemyStats.Health.Value=1000
 tower.Flamethrower(model,{leadMob});assert(leadMob.EnemyStats.Health.Value==500)
 detection:Destroy()
end
-- Actual client presentation: repeated pulses, upgrades, interruptions, shutdown.
local speed=1;local running=true
local Flames=load('presentation').new(function() return speed end,function() return running end)
local first=node('Sound','0',root);local second=node('Sound','1',root)
local emitter=node('ParticleEmitter','Fire',attachment);emitter.Enabled=false
local otherEmitter=node('ParticleEmitter','Fire2',attachment);otherEmitter.Enabled=false
local function step(dt) heartbeat:Fire(dt) end
Flames:Pulse(model,first,emitter);assert(first.IsPlaying and emitter.Enabled)
step(.5);Flames:Pulse(model,first,emitter);step(.5)
assert(first.IsPlaying and first.PlayCalls==1,'refreshes extend one loop without restarting it')
Flames:Pulse(model,second,otherEmitter)
assert(not first.IsPlaying and not emitter.Enabled and second.IsPlaying and otherEmitter.Enabled,'upgrade stops old assets')
step(.76);assert(not second.IsPlaying and not otherEmitter.Enabled and not Flames.Connection)
Flames:Pulse(model,first,emitter);value(config,'Stunned',true);step(.01)
assert(not first.IsPlaying and not emitter.Enabled);config.Stunned:Destroy()
Flames:Pulse(model,first,emitter);speed=0;step(.01);assert(not first.IsPlaying)
speed=1;Flames:Pulse(model,first,emitter);speed=1.5;step(.4)
assert(first.PlaybackSpeed==1.5 and first.IsPlaying);step(.11);assert(not first.IsPlaying,'burst deadline follows game speed')
speed=1;Flames:Pulse(model,first,emitter);running=false;step(.01)
assert(not first.IsPlaying);Flames:Pulse(model,first,emitter);assert(not first.IsPlaying,'late terminal events cannot restart fire')
running=true;Flames:Pulse(model,first,emitter);model.Parent=nil;step(.01);assert(not first.IsPlaying)
model.Parent=towers;local health=node('Folder','Health',config);value(health,'HealthValue',100)
Flames:Pulse(model,first,emitter);health.HealthValue.Value=0;step(.01);assert(not first.IsPlaying);health:Destroy()
-- Integration wrapper still cleans old sound even if the new weapon/emitter is missing.
local visualEnv=setmetatable({Flames=Flames,getTowerPrimaryAttackSound=function() return first end},{__index=getfenv()})
local visual=assert(loadstring(sources.visual..'\nreturn visualTowerEffect'));setfenv(visual,visualEnv);local pulse=visual()
node('ParticleEmitter','Fire',attachment);pulse(model,'FireFlame',a);assert(first.IsPlaying)
weapon:Destroy();pulse(model,'FireFlame',a);step(.8);assert(not first.IsPlaying)
Flames:Pulse(model,second,nil);Flames:Destroy();assert(not second.IsPlaying and not Flames.Connection)
print('Flamethrower passed: actual target modes, active/pending/expired burns, detection/aggro, scheduler target overrides, cone alignment/detection, single-enemy fallback, upgrade-safe sound/emitter cleanup, game-speed/stun/death/sale/pause/end/shutdown')
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau') as f:
    f.write(code)
    f.flush()
    subprocess.run(['/workspace/tools/luau-0.745/luau', f.name], check=True)
