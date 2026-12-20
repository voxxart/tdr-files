"""Execute actual legacy attack entrypoints with the shared armor module, including Shocker requests."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = root / 'Tower Defense R'
server = (base / 'ServerScriptService/Main/TowerServer.luau').read_text()
def function(name):
    start = server.index('function tower.' + name + '(')
    return server[start:server.index('\nend\n', start) + 5]
start = server.index('local function dealScramblerDamage(')
scrambler = server[start:server.index('\nend\n', start) + 5]
code = 'local engine=(function()\n' + (root / 'tests/fixtures/settings-engine.luau').read_text() + '\nend)()\n'
code += 'local EnemyResistance=(function()\n' + (base / 'ReplicatedStorage/GameModules/EnemyResistance.luau').read_text() + '\nend)()\n'
code += r'''
local node=engine.Node
local function value(parent,class,name,v) local n=node(class,name,parent);n.Value=v;return n end
local vec
vec=function(x) return setmetatable({X=x,Y=0,Z=0},{__sub=function(a,b) return {Magnitude=math.abs(a.X-b.X)} end}) end
local game={ReplicatedStorage={GameModules={WaitForChild=function() return EnemyResistance end,CombatProfiles={Resolve=function() return 'Explosion' end}}},ServerScriptService={EnemySystem={EnemyRuntime={Get=function() end}}}}
local require=function(dep) return dep end
local math_min,math_max,math_round,math_huge=math.min,math.max,math.round,math.huge
local queued={}
local Match={Capture=function() return 1 end,After=function(_,seconds,fn) table.insert(queued,{Seconds=seconds,Callback=fn}) end}
local GAME_SPEED=1
local eventCalls=0
local ReplicatedStorage={Events={Shocker={LightningBolt={FireAllClients=function() eventCalls+=1 end}}}}
local tower={};local MobsFolder=node('Folder','Mobs');local MobSet={};local CachedPlayers={}
local recorded=0
local QuestMetrics={Hit=function(_,_,amount) recorded+=amount end,Add=function() end,Unique=function() end}
local Instance={new=function(class) return node(class,class) end}
local Enum={AnimationPriority={Action=1}}
local config=node('Folder','Config')
value(config,'NumberValue','Damage',500);value(config,'NumberValue','Range',20);value(config,'NumberValue','SplashRadius',20)
value(config,'NumberValue','TotalDamage',0);local detection=value(config,'BoolValue','LeadDetection',false)
local shocker=node('Folder','Shocker',config);value(shocker,'IntValue','ChainCount',1);value(shocker,'NumberValue','StunTime',2)
local secondary=node('Folder','Secondary',config);value(secondary,'NumberValue','Damage',500);value(secondary,'NumberValue','SplashRadius',20)
local model=node('Model','Tower');config.Parent=model
local rootPart=node('Part','HumanoidRootPart',model);rootPart.Position=vec(0)
local weapon=node('Model','Weapon',model);local handle=node('Part','Handle',weapon);node('Attachment','Lightning',handle)
local enemy=node('Model','Enemy',MobsFolder);MobSet[enemy]=true
local hitbox=node('Part','Hitbox',enemy);hitbox.Position=vec(1)
function enemy:FindFirstChildOfClass(class) return if class=='Animator' then self.Animator else nil end
local stats=node('Folder','EnemyStats',enemy)
local hp=value(stats,'NumberValue','Health',10000);value(stats,'NumberValue','MaxHealth',10000)
local lead=value(stats,'BoolValue','Lead',true);local armor=value(stats,'IntValue','ArmorValue',1)
local noStun=value(stats,'BoolValue','NoStun',true);local stunTier=value(stats,'IntValue','StunValue',1)
local effects=node('Folder','Effects',enemy);local stunTime=value(effects,'NumberValue','StunTime',0);local isStunned=value(effects,'BoolValue','IsStunned',false)
'''
code += 'local DirectDamage=(function()\n' + (base / 'ServerScriptService/TowerSystem/DirectDamage.luau').read_text() + '\nend)()\n'
code += '\n'.join(function(name) for name in ['Splash', 'AOE', 'Shocker', 'SecondarySplash']) + '\n' + scrambler
code += r'''
local function reset()
 hp.Value=10000;config.TotalDamage.Value=0;recorded=0;stunTime.Value=0;isStunned.Value=false
end
local function check(name,attack,expected)
 reset();attack()
 assert(hp.Value==10000-expected,name..' damage did not match tier '..armor.Value)
 assert(recorded==expected,name..' quest credit did not match actual damage')
end
for tier,expected in {400,300,200,100,5,0} do
 armor.Value=tier;stunTier.Value=tier
 for _,detects in {false,true} do
  detection.Value=detects
  local amount=if detects then 500 else expected
  check('Splash',function() tower.Splash(vec(0),model) end,amount)
  check('AOE',function() tower.AOE(nil,model,4) end,amount)
  check('Shocker',function() tower.Shocker(enemy,model) end,amount)
  assert(stunTime.Value==(if tier<6 then 2 else 0),'Shocker must queue raw duration only for nonimmune targets')
  check('SecondarySplash',function() tower.SecondarySplash(enemy,model) end,amount)
  reset();local actual,healthDamage=dealScramblerDamage(stats,500,config)
  assert(actual==amount and healthDamage==amount and hp.Value==10000-amount,'Scrambler armor tier '..tier)
 end
end
-- Secondary override wins over the primary configuration for direct and splash hits.
armor.Value=6;detection.Value=false
local override=value(secondary,'BoolValue','LeadDetection',true)
check('Secondary true',function() tower.SecondarySplash(enemy,model) end,500)
local other=node('Model','Adjacent',MobsFolder);MobSet[other]=true
local adjacentStats=stats:Clone();adjacentStats.Parent=other
local adjacentHit=node('Part','Hitbox',other);adjacentHit.Position=vec(2)
reset();adjacentStats.Health.Value=10000;tower.SecondarySplash(enemy,model)
assert(hp.Value==9500 and adjacentStats.Health.Value==9500 and recorded==1000,'secondary detection applies to adjacent splash')
override.Value=false;detection.Value=true
reset();adjacentStats.Health.Value=10000;tower.SecondarySplash(enemy,model)
assert(hp.Value==10000 and adjacentStats.Health.Value==10000 and recorded==0,'explicit secondary false must not inherit primary detection')
MobSet[other]=nil;other:Destroy();override:Destroy()
-- Shocker visual lifetime matches reduced stun time rather than its unscaled request.
local track={IsPlaying=false,Play=function(self) self.IsPlaying=true end,Stop=function(self) self.IsPlaying=false end}
enemy.Animator={GetPlayingAnimationTracks=function() return {} end,LoadAnimation=function() return track end}
for tier,seconds in {1.6,1.2,.8,.4,.02,0} do
 reset();stunTier.Value=tier;table.clear(queued);tower.Shocker(enemy,model)
 assert(#queued==(if seconds>0 then 1 else 0),'immune stun animation must not start')
 if seconds>0 then
  assert(math.abs(queued[1].Seconds-seconds)<1e-8 and track.IsPlaying)
  queued[1].Callback();assert(not track.IsPlaying)
 end
end
reset();stunTier.Value=1;isStunned.Value=true;table.clear(queued);tower.Shocker(enemy,model)
assert(stunTime.Value==0 and #queued==0,'Shocker must not requeue an existing stun')
-- Defense remains before armor for splash; normal Defense remains separate.
detection.Value=false;armor.Value=1
local exp=node('Folder','ExplosionDefense',stats);value(exp,'NumberValue','DefenseValue',.5)
config.Damage.Value=100;check('Explosion defense and armor',function() tower.Splash(vec(0),model) end,54)
-- Scrambler keeps its existing shield overflow, but armor is applied only once.
config.Damage.Value=500;local shield=node('Folder','ShieldHealth',stats);value(shield,'NumberValue','Health',30)
reset();local actual,healthDamage=dealScramblerDamage(stats,500,config)
assert(actual==400 and healthDamage==370 and shield.Health.Value==0 and hp.Value==9630)
print('Enemy resistance combat passed: actual Splash, AOE, Shocker, SecondarySplash and Scrambler; six tiers, detection overrides, raw stun requests, visual duration, defense, capped credit and shield overflow')
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau') as f:
    f.write(code)
    f.flush()
    subprocess.run(['/workspace/tools/luau-0.745/luau', f.name], check=True)
