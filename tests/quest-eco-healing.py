"""Run the actual Outlaw payout and Tree capped-heal quest hooks."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/ServerScriptService/Main/TowerServer.luau').read_text()
a=s.index('function tower.Cowboy(');b=s.index('function tower.Shotgunner(',a)
cowboy=s[a:b]
s=(root/'Tower Defense R/ServerScriptService/TowerSystem/Supports/Tree.luau').read_text()
a=s.index('hp.Value = math_min(v + healAmount.Value, mx.Value)');b=s.index('\n\t\t\t\tend',a)
heal=s[a:b]
code=r'''
local function node(fields)
 local n=fields or {};function n:FindFirstChild(name) return self[name] end;return n
end
local eco=0
local QuestMetrics={Economy=function(_,amount) eco+=amount end}
local tower={}
local player=node({Cash={Value=0}})
local config=node({KillCount={Value=3},Kills={Value=2},CashReward={Value=75}})
local model=node()
'''+cowboy+r'''
tower.Cowboy(config,player,model);assert(eco==0 and player.Cash.Value==0)
config.Kills.Value=3
tower.Cowboy(config,player,model);assert(eco==75 and player.Cash.Value==75)
tower.Cowboy(config,player,model);assert(eco==75,'same kill threshold paid twice')
local restored=0
tower.QuestAdd=function(source,key,amount) assert(source==config and key=='Healing');restored+=amount end
local hp={Value=90};local mx={Value=100};local healAmount={Value=30}
local math_min,math_max=math.min,math.max
local function applyTreeHeal()
 local v=hp.Value
'''+heal+r'''
end
applyTreeHeal();assert(hp.Value==100 and restored==10,'Tree credited overheal')
applyTreeHeal();assert(restored==10,'full-health target added healing')
hp.Value=50;applyTreeHeal();assert(hp.Value==80 and restored==40)
print('Eco/healing quest hooks: accepted Outlaw payouts once and actual Tree healing without overheal passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
