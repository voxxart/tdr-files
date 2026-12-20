"""Execute Beamer through the real combat scheduler while stunned and recovering."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R/ServerScriptService/TowerSystem'
phaser=(base/'Phaser.luau').read_text();scheduler=(base/'CombatScheduler.luau').read_text()
code=r'''
local function node(children)
 local n={Parent=true,Attributes={}}
 for k,v in children or {} do n[k]=v end
 function n:FindFirstChild(k) return self[k] end
 function n:GetAttribute(k) return self.Attributes[k] end
 return n
end
local function vec(x) return setmetatable({X=x},{__sub=function(a,b) return {Magnitude=math.abs(a.X-b.X)} end}) end
local now,wall=10,100
local os={clock=function() return wall end}
local Match={Now=function() return now end,Capture=function() return 1 end,IsCurrent=function(g) return g==1 end}
local lost=0
local rep={Events={Beamer={LostTarget={FireAllClients=function() lost+=1 end}}}}
local game={ServerScriptService={Simulation={MatchService=Match}},GetService=function() return rep end}
local script={Parent={DirectDamage={Apply=function() error('stunned/recharging Beamer cannot hit') end}}}
local require=function(m) return m end
local workspace={Info={GameSpeed={Value=1}}}
local task={spawn=function(f) f() end}
local warn=function(s) error(s) end
local Phaser=(function()
'''+phaser+r'''
end)()
local Scheduler=(function()
'''+scheduler+r'''
end)()
local states=node({StandBy={Value=false},Charging={Value=false},LockedOn={Value=true},Cooldown={Value=false}})
local config=node({Range={Value=50},Damage={Value=80},Health=node({HealthValue={Value=100}}),
 BeamerSettings=node({States=states,ChargeCooldown={Value=2},OverHeatCooldown={Value=3}})})
local model=node({HumanoidRootPart={Position=vec(0)}})
local enemy=node({Hitbox={Position=vec(1)},EnemyStats=node({Health={Value=1000},MaxHealth={Value=1000}})})
local searches=0
local tower={FindTarget=function() searches+=1;return enemy end}
local controller=Phaser.new({Tower=tower,IsCorrupted=function() return false end,Info={},GetGameSpeed=function() return 1 end})
tower.PhaserTick=controller.Tick
local data={config=config,isPhaser=true,MatchGeneration=1,phaserPhase='LockedOn',phaserTarget=enemy,
 phaserBaseDamage=20,phaserDamage=80,phaserNextShot=10,phaserNextIncrease=10}
local towers={[model]=data}
local scheduler=Scheduler.new({Tower=tower,Towers=towers,Phaser=controller,Projectiles={Cancel=function() end}})
config.Stunned={Value=2}
scheduler:Step()
assert(data.phaserPhase=='Cooldown' and data.phaserTarget==nil and data.phaserPhaseEnd==13)
assert(config.Damage.Value==20 and data.phaserDamage==20 and data.phaserNextShot==nil and data.phaserNextIncrease==nil)
assert(not states.LockedOn.Value and not states.Charging.Value and states.Cooldown.Value)
assert(lost==1 and searches==0)
now=11;wall=101;scheduler:Step()
assert(data.phaserPhaseEnd==13 and lost==1,'stun continually restarted overcharge')
config.Stunned=nil
now=12;scheduler:Step();assert(data.phaserPhase=='Cooldown' and searches==0 and lost==1)
now=13;scheduler:Step();assert(data.phaserPhase=='StandBy' and data.phaserTarget==nil)
now=13.1;scheduler:Step();assert(data.phaserPhase=='Charging' and searches==1 and data.phaserPhaseEnd==15.1)
assert(data.phaserDamage==20,'ramp survived stun')
-- A stun during charging, even paused, must also drop the pending target.
workspace.Info.GameSpeed.Value=0
config.Attributes.StunnedUntil=200
now=14;scheduler:Step()
assert(data.phaserTarget==nil and data.phaserPhase=='Cooldown' and lost==2)
now=15;scheduler:Step();assert(lost==2 and data.phaserPhaseEnd==17)
config.Attributes.StunnedUntil=nil;workspace.Info.GameSpeed.Value=1
now=20;scheduler:Step();assert(data.phaserPhase=='StandBy')
print('Beamer stun: scheduler reset, one lost-target event, base damage/timer reset, stable overcharge, fresh charging and paused/attribute stuns passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
