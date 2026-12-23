"""Run Noobicus's actual stomp with a source cancelled before stun expiry."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
lifetime=(root/'Tower Defense R/ServerScriptService/TowerSystem/StunLifetime.luau').read_text()
noobicus=(root/'Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Noobicus.luau').read_text()
a=noobicus.index('local function doStomp(');b=noobicus.index('-- 👹 Summon',a)
stomp=noobicus[a:b]
unit_damage=(root/'Tower Defense R/ServerScriptService/EnemyAttacks/Behaviors/UnitAreaDamage.luau').read_text()
a=noobicus.index('local function doAirStrike(');b=noobicus.index('-- 🛡 Shield',a)
airstrike=noobicus[a:b]
code=r'''
local function signal()
 local s={F={}};function s:Connect(f) table.insert(self.F,f) end
 function s:Fire() for _,f in self.F do f() end end;return s
end
local heartbeat=signal()
local function node(children)
 local n={Children=children or {},Attributes={},_Parent=true}
 function n:FindFirstChild(k) return self.Children[k] end
 function n:SetAttribute(k,v) self.Attributes[k]=v end
 function n:Destroy() local p=self.Parent;self.Parent=nil;if type(p)=='table' and p.Children then p.Children[self.Name]=nil end end
 return setmetatable(n,{__index=function(self,k) if k=='Parent' then return rawget(self,'_Parent') end;return self.Children[k] end,__newindex=function(self,k,v)
  if k=='Parent' then rawset(self,'_Parent',v);if v and v.Children then v.Children[self.Name]=self end else rawset(self,k,v) end
 end})
end
local time=0
local os={clock=function() return time end}
local game={GetService=function() return {Heartbeat=heartbeat} end}
local workspace={Info={GameSpeed={Value=1}},FindFirstChild=function() return nil end}
local UnitAreaDamage=(function()
'''+unit_damage+r'''
end)()
local Settings={Abilities={Stomp={UnitDamage=100},AirStrike={ImpactAt=3}}}
local Instance={new=function() return node() end}
local StunLifetime=(function()
'''+lifetime+r'''
end)()
local function pos(x) return setmetatable({X=x},{__sub=function(a,b) return {Magnitude=math.abs(a.X-b.X)} end}) end
local config=node()
local tower=node({Config=config,HumanoidRootPart={Position=pos(1)}})
local enemy=node({Hitbox={Position=pos(0)}})
local TowersFolder={GetChildren=function() return {tower} end}
local Match={Now=function() return time end}
local COOLDOWNS={Stomp=35,AirStrike=20};local STOMP_DURATION=2;local STOMP_RADIUS=250
local AnimateBoss={FireAllClients=function() end};local ShockWaveEvent={FireAllClients=function() end}
local damageTower=function() return false end
local killTower=function() end
local state={}
local waitAbilityPoint=function() end
local runAbility=function(_,_,_,_,_,callback) callback();error('source boss cancelled') end
local task={wait=function() error('source boss cancelled') end}
'''+stomp+r'''
local ok=pcall(doStomp,enemy,state)
assert(not ok and config:FindFirstChild('Stunned'),'stomp was not applied before cancellation')
enemy:Destroy() -- Boss no longer exists, and its scoped task is already cancelled.
time=2.9;heartbeat:Fire();assert(config:FindFirstChild('Stunned'))
time=3;heartbeat:Fire();assert(not config:FindFirstChild('Stunned'),'dead source stranded tower stun')
-- A refreshed legacy marker outlives its original expiry without inheriting boss scope.
local marker=StunLifetime.Apply(config,2)
StunLifetime.Track(config,marker,8)
time=5;heartbeat:Fire();assert(marker.Parent==config)
time=8;heartbeat:Fire();assert(not marker.Parent)
workspace.Info.GameSpeed.Value=1.5
StunLifetime.Apply(config,3);time=10;heartbeat:Fire();assert(not config:FindFirstChild('Stunned'))
''' + r'''
-- Execute the actual airstrike impact; surviving targets receive server stuns.
local function towerAt(x)
 local c=node({Health=node({HealthValue={Value=1000}})})
 return node({Config=c,PrimaryPart={Position=pos(x)}})
end
local primary=towerAt(1);local nearby=towerAt(2);local distant=towerAt(20)
TowersFolder.GetChildren=function() return {primary,nearby,distant} end
local getRandomTower=function() return primary end
local killingInProgress={}

runAbility=function(_,_,_,_,_,callback) callback() end
local AIRSTRIKE_SPLASH_RADIUS=5;local AIRSTRIKE_STUN_DURATION=5
local AirStrikeEvent={FireAllClients=function() end}
local scope={Own=function(_,v) return v end,Destroy=function(_,v) v:Destroy() end,Play=function() end}
task.wait=function(dt) time+=dt end
local damageTower=function(t,amount)
 t.Config.Health.HealthValue.Value-=amount
 return t.Config.Health.HealthValue.Value<=0
end
''' +airstrike+r'''
workspace.Info.GameSpeed.Value=1
local source=node({AnimationController={LoadAnimation=function() return node() end},Animations={Summon={}}})
doAirStrike(source,{castResources={}})
assert(primary.Config.Health.HealthValue.Value==910 and nearby.Config.Health.HealthValue.Value==970)
assert(primary.Config:FindFirstChild('Stunned') and nearby.Config:FindFirstChild('Stunned'))
assert(not distant.Config:FindFirstChild('Stunned'))
source:Destroy()
time+=5;heartbeat:Fire()
assert(not primary.Config:FindFirstChild('Stunned') and not nearby.Config:FindFirstChild('Stunned'),'airstrike survived source but stun never cleared')
print('Boss stun expiry: actual Noobicus stomp, interrupted source task, boss death, refresh and initial timescale passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
