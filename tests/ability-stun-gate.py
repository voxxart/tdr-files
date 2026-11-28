"""Execute real server ability validation and its client feedback guard."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
server=(root/'Tower Defense R/ServerScriptService/Main/TowerServer.luau').read_text()
client=(root/'Tower Defense R/StarterGui/GameGui/GameController.client.luau').read_text()
stun=server[server.index('local function corruptionStunned('):server.index('local function corruptionFace(')]
gate=server[server.index('local function canUseTowerAbility('):server.index('CommanderBuff.OnServerEvent:Connect')]
a=client.index('local function towerAbilityStunned(');b=client.index('\nhoverGui.Active',a)
clientGuard=client[a:b]
code=r'''
local function node(children)
 local n={Parent=true,Attributes={}}
 for k,v in children or {} do n[k]=v end
 function n:FindFirstChild(k) return self[k] end
 function n:GetAttribute(k) return self.Attributes[k] end
 function n:IsA(k) return k=='Model' or k=='NumberValue' and type(self.Value)=='number' end
 return n
end
local Match={Capture=function() return 1 end,IsCurrent=function() return true end}
local isCorruptedTower=function() return false end
local typeof=function() return 'Instance' end
local TowersWorkspace={}
local os_clock=function() return 100 end
local math_huge=math.huge
local AbilityStunErrors={}
local errors={}
local tower={Error=function(_,text) table.insert(errors,text) end}
'''+stun+gate+clientGuard+r'''
local player={Name='Owner'}
local cfg=node({Owner={Value='Owner'},Health=node({HealthValue={Value=100}})})
local model=node({Config=cfg});model.Parent=TowersWorkspace
assert(canUseTowerAbility(player,model) and not towerAbilityStunned(cfg))
cfg.Stunned=node({Value=5})
assert(not canUseTowerAbility(player,model) and towerAbilityStunned(cfg))
assert(errors[1]=='Cannot use ability while tower is stunned!')
cfg.Stunned.Value=0
assert(canUseTowerAbility(player,model) and not towerAbilityStunned(cfg))
cfg.Stunned=nil;cfg.Attributes.StunnedUntil=101
assert(not canUseTowerAbility(player,model) and towerAbilityStunned(cfg))
cfg.Attributes.StunnedUntil=nil
assert(canUseTowerAbility(player,model) and not towerAbilityStunned(cfg))
cfg.Owner.Value='Other';assert(not canUseTowerAbility(player,model))
cfg.Owner.Value='Owner';cfg.Health.HealthValue.Value=0
assert(not canUseTowerAbility(player,model))
print('Ability stun gate: live/expired markers, numeric stun, recovery, ownership and death validation passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
