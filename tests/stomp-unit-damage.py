"""Run shared unit AoE plus the actual Noobicus/Honorary stomp entrypoints."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = root / 'Tower Defense R/ServerScriptService/EnemyAttacks'
sources = {
    'engine': (root / 'tests/fixtures/settings-engine.luau').read_text(),
    'damage': (base / 'Behaviors/UnitAreaDamage.luau').read_text(),
    'settings': (base / 'Bosses/NoobicusSettings.luau').read_text(),
}
noobicus = (base / 'Bosses/Noobicus.luau').read_text()
honorary = (base / 'Honorary.server.luau').read_text()
sources['noobicus'] = noobicus[noobicus.index('local function doStomp('):noobicus.index('local function tryReward(')]
sources['honorary'] = honorary[honorary.index('function doStomp('):honorary.index('function doSummon(')]
sources['constants'] = honorary[honorary.index('local STOMP_UNIT_DAMAGE'):honorary.index('local STOMP_DURATION')]
code = 'local sources={}\n' + ''.join(f'sources.{k}=[====[{v}]====]\n' for k, v in sources.items())
code += r'''
local engine=assert(loadstring(sources.engine))();local node=engine.Node
local function vec(x,y,z)
 return setmetatable({X=x,Y=y or 0,Z=z or 0},{
  __sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end,
  __index=function(v,k)
   if k=='Dot' then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
   if k=='Magnitude' then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
  end,
 })
end
local workspace=node('Workspace','Workspace')
local env=setmetatable({workspace=workspace},{__index=getfenv()})
local fn=assert(loadstring(sources.damage));setfenv(fn,env)
local UnitAreaDamage=fn()
UnitAreaDamage.Apply(vec(0),250,100) -- Missing Units is allowed.
local units=node('Folder','Units',workspace)
local function unit(x,hp,y,z)
 local u=node('Model','Unit',units);local stats=node('Folder','EnemyStats',u)
 local health=node('NumberValue','Health',stats);health.Value=hp
 local hit=node('BasePart','Hitbox',u);hit.Position=vec(x,y,z)
 local root=node('BasePart','HumanoidRootPart',u);root.Position=vec(9000)
 u.PrimaryPart=root
 return u
end
local near=unit(249,250);local edge=unit(250,250);local above=unit(0,250,251)
local diagonal=unit(200,250,200);local low=unit(1,50)
local dead=unit(1,250);dead:SetAttribute('Dead',true)
local zero=unit(1,0);local noHit=unit(1,250);noHit.Hitbox:Destroy()
local wrong=unit(1,250);wrong.EnemyStats.Health:Destroy();node('StringValue','Health',wrong.EnemyStats).Value='250'
local retired=node('Folder','Retired',units)
local oldHit=node('BasePart','Hitbox',retired);oldHit.Position=vec(0)
local opposite=unit(300,250);opposite.PrimaryPart.Position=vec(0)
UnitAreaDamage.Apply(vec(0),250,100)
assert(near.EnemyStats.Health.Value==150 and low.EnemyStats.Health.Value==0)
assert(edge.EnemyStats.Health.Value==250 and above.EnemyStats.Health.Value==250 and diagonal.EnemyStats.Health.Value==250)
assert(dead.EnemyStats.Health.Value==250 and zero.EnemyStats.Health.Value==0 and noHit.EnemyStats.Health.Value==250)
assert(opposite.EnemyStats.Health.Value==250,'client-rendered root was used instead of Hitbox')
assert(low.Parent==units and not low:GetAttribute('Dead'),'AoE bypassed the unit death lifecycle')
UnitAreaDamage.Apply(vec(0),250,25,true)
assert(near.EnemyStats.Health.Value==125 and edge.EnemyStats.Health.Value==225 and low.EnemyStats.Health.Value==0)
for _,bad in {0,-5,math.huge,0/0,'100'} do UnitAreaDamage.Apply(vec(0),250,bad) end
assert(near.EnemyStats.Health.Value==125,'invalid damage healed or damaged a unit')
local integer=unit(0,150);integer.EnemyStats.Health:Destroy()
local ih=node('IntValue','Health',integer.EnemyStats);ih.Value=150
UnitAreaDamage.Apply(vec(0),250,100);assert(ih.Value==50)
for _,u in units:GetChildren() do u:Destroy() end

-- Execute Noobicus: no unit/tower damage until its existing impact wait resumes.
local Settings=assert(loadstring(sources.settings))()
local STOMP_DURATION=2;local STOMP_RADIUS=250
local TowersFolder=node('Folder','Towers',workspace)
local t=node('Model','Tower',TowersFolder);local cfg=node('Folder','Config',t)
local root=node('BasePart','HumanoidRootPart',t);root.Position=vec(1);t.PrimaryPart=root
local boss=node('Model','Boss',workspace);local hit=node('BasePart','Hitbox',boss);hit.Position=vec(0)
local stunned,damage=0,0
local damageTower=function(_,amount) damage+=amount;return false end
local killTower=function() error('tower should survive') end
local StunLifetime={Apply=function(_,seconds) stunned+=seconds end}
local ShockWaveEvent={FireAllClients=function() end}
local scope={Play=function() end}
local pending
local function runAbility(_,_,_,_,_,callback)
 pending=coroutine.create(callback);assert(coroutine.resume(pending))
end
local function waitAbilityPoint(_,key) assert(key=='ImpactAt');coroutine.yield() end
''' + sources['noobicus'] + r'''
near=unit(249,250);edge=unit(250,250)
doStomp(boss,{})
assert(near.EnemyStats.Health.Value==250 and damage==0)
assert(coroutine.resume(pending))
assert(near.EnemyStats.Health.Value==150 and edge.EnemyStats.Health.Value==250 and damage==10 and stunned==3)
Settings.Abilities.Stomp.UnitDamage=30
doStomp(boss,{});assert(coroutine.resume(pending))
assert(near.EnemyStats.Health.Value==120 and damage==20,'unit tuning changed tower damage')

-- Honorary uses the same 3D radius, including its existing exact boundary.
local COOLDOWNS={Stomp=32}
local getGameSpeed=function() return 1 end
local AnimateBossEvent={FireAllClients=function() end}
local TowerList={t}
local isValidTower=function() return true end
local isFlyingTower=function() return false end
local getTowerCache=function() return {hrp=root} end
local function distSq(a,b) local d=a-b;return d:Dot(d) end
local damageTowerFlat=damageTower
local Instance={new=function(class) return node(class,class) end}
''' + sources['constants'] + sources['honorary'] + r'''
local state={Clock={Now=function() return 0 end}};doStomp(boss,state)
assert(near.EnemyStats.Health.Value==20 and edge.EnemyStats.Health.Value==150 and damage==30)
assert(cfg.Stunned.Value==4 and state.currentAbility==nil)
STOMP_UNIT_DAMAGE=5;doStomp(boss,state)
assert(near.EnemyStats.Health.Value==15 and edge.EnemyStats.Health.Value==145 and damage==40)
print('Stomp unit damage: server positions, sphere/boundary, health clamps, invalid/dead units and actual Noobicus/Honorary impacts passed')
'''
with tempfile.TemporaryDirectory() as directory:
    path = Path(directory) / 'stomp-unit-damage.luau'
    path.write_text(code)
    subprocess.run(['/workspace/tools/luau-0.745/luau', str(path)], check=True)
