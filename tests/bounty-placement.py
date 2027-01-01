"""Execute Bounty's server acceptance boundary and client aiming/cancellation flow."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
server=(root/'Tower Defense R/ServerScriptService/Main/TowerServer.luau').read_text()
server=server[server.index('local ActiveBounties = {}'):server.index('local placeBountyFunction =')]
clientSource=(root/'Tower Defense R/StarterGui/GameGui/GameController.client.luau').read_text()
client=clientSource[clientSource.index('beginBountyAbility = function('):clientSource.index('script.Destroying:Connect(function() if cancelBountyPlacement')]
a=clientSource.index('UserInputService.InputBegan:Connect(function(input, processed)')
b=clientSource.index('\n\tif processed then',a)
qguard=clientSource[a:b]+'\nend)\n'
code=r'''
local QuestMetrics={Add=function() end,Economy=function() end}
local function signal()
 local s={F={}}
 function s:Connect(fn) local c={Live=true};self.F[c]=fn;function c:Disconnect() self.Live=false end;return c end
 function s:Fire(...) for c,fn in self.F do if c.Live then fn(...) end end end
 return s
end
local function node(children)
 local n={Parent=true,Signal=signal(),Attributes={}}
 for k,v in children or {} do n[k]=v end
 function n:FindFirstChild(k) return self[k] end
 function n:GetAttribute(k) return self.Attributes[k] end
 function n:SetAttribute(k,v) self.Attributes[k]=v end
 function n:GetPropertyChangedSignal() return self.Signal end
 function n:IsA(k) return self.Kind==k end
 function n:Destroy() self.Parent=nil end
 function n:Clone() return node({Cash={Text=''},PrimaryPart=true,PivotTo=function() end}) end
 function n:PivotTo() end
 return n
end
local vec
vec=function(x)
 return setmetatable({X=x,Y=0,Z=0,Kind='Vector3'},{__sub=function(a,b) return {Magnitude=math.abs(a.X-b.X),Unit=vec(1)} end})
end
local function typeof(v) return if type(v)=='table' and v.Kind then v.Kind else type(v) end
local math_min,math_max,math_huge,math_round=math.min,math.max,math.huge,math.round
local queued={}
local task_spawn=function(f) table.insert(queued,f) end
local elapsed=0
local Match={Capture=function() return 1 end,IsCurrent=function() return true end,Now=function() return elapsed end,Wait=function(_,n) elapsed+=n;return true end}
local player=node({Cash={Value=0}})
local config=node({Gunslinger=node({Kind='BoolValue',Value=true}),CanBuff={Value='Yes'},Range={Value=50},BuffCooldown={Value=20},BuffLegnth={Value=5},
 Buffs=node({DamageIncrease={Value=10}}),Damage={Value=30},BountyTarget={Value=nil},ABILITYACTIVE={Value=false}})
local tower=node({Config=config,PrimaryPart={Position=vec(0)}})
local canUseTowerAbility=function(p,t) return p==player and t==tower end
local getAbilityCooldownMultiplier=function() return 1 end
local getEcoDebuffMultiplier=function() return 1 end
local events={Error={FireClient=function() end}}
local ReplicatedStorage={Particle={Bounty=node()},Events=node()}
local MobSet={}
'''+'local Abilities=(function()\n'+(root/'Tower Defense R/ReplicatedStorage/GameModules/TowerAbilities.luau').read_text()+'\nend)()\nlocal Cooldowns=(function()\n'+(root/'Tower Defense R/ServerScriptService/TowerSystem/AbilityCooldowns.luau').read_text()+'\nend)()\n'+r'''
local abilityCooldowns=Cooldowns.new({Abilities=Abilities,Match=Match,Multiplier=getAbilityCooldownMultiplier})
'''+server+r'''
assert(not placeBounty(player,tower,vec(2)).Success)
assert(config.CanBuff.Value=='Yes' and config.Damage.Value==30 and #queued==0)
assert(not placeBounty(player,tower,vec(500)).Success)
local enemy=node({Hitbox={Position=vec(2)},Head=node(),EnemyStats=node({Health=node({Value=100}),MaxHealth={Value=100}})})
MobSet[enemy]=true
local receipt=placeBounty(player,tower,vec(2))
assert(receipt.Success and receipt.Cooldown==20 and config.CanBuff.Value=='No' and config.Damage.Value==40)
assert(#queued==1 and elapsed==0,'server did not acknowledge before waiting')
assert(not placeBounty(player,tower,vec(2)).Success,'cooldown bypassed')
queued[1]()
assert(elapsed==20 and config.Damage.Value==30 and config.CanBuff.Value=='Yes' and not config.ABILITYACTIVE.Value)
-- Execute the actual client placement body with deterministic input/render boundaries.
local towerAbilityStunned=function() return false end
local rejectStunnedAbility=function() return false end
local rejectStunnedAbilityAtPointer=function() return false end
local selectedTower=tower
local GameWrapUp=false
local selecting,bountyPlacementActive,placing=false,false,false
local aimModel,followConn,clickConn,cancelBountyPlacement
local beginBountyAbility
local GunslingerButton=node({Activated=signal(),Cooldown={Count={Text=''},Visible=false}})
local gui={Messages={AimOutlaw={Visible=false}}}
ReplicatedStorage.Particle.AssignBounty=node()
local workspace={Visual={},Info={GameSpeed={Value=1}}}
local info=workspace.Info
local previewsRemoved=0
local RemovePlaceholderTower=function() previewsRemoved+=1 end
local render=signal();local input=signal()
local RunService={RenderStepped=render}
local UserInputService={InputBegan=input}
local Enum={UserInputType={MouseButton1=1,Touch=2},KeyCode={Q='Q'}}
function UserInputService:GetFocusedTextBox() return nil end
local CFrame={new=function() return {} end}
local MouseRaycast2=function() return node({Kind='RaycastResult',Position=vec(2)}) end
local tick=function() return 1 end
local script={Destroying=signal()}
local calls=0
local functions={WaitForChild=function()
 return {InvokeServer=function() calls+=1;return {Success=false} end}
end}
local task={spawn=function(f) table.insert(queued,f) end}
'''+client+qguard+r'''
GunslingerButton.Activated:Connect(function() beginBountyAbility(selectedTower,false) end)
GunslingerButton.Activated:Fire()
assert(bountyPlacementActive and selecting and previewsRemoved==1 and (tower:GetAttribute('AbilityCooldownRemaining') or 0)==0)
render:Fire();input:Fire({UserInputType=1},false)
assert(calls==1 and bountyPlacementActive and (tower:GetAttribute('AbilityCooldownRemaining') or 0)==0,'rejection consumed cooldown')
input:Fire({UserInputType=3,KeyCode='Q'},false)
assert(not bountyPlacementActive and not selecting and not gui.Messages.AimOutlaw.Visible and aimModel==nil)
GunslingerButton.Activated:Fire();render:Fire()
functions.WaitForChild=function() return {InvokeServer=function() tower:SetAttribute('AbilityCooldownRemaining',20);return {Success=true,Cooldown=20} end} end
input:Fire({UserInputType=1},false)
assert(not bountyPlacementActive and tower:GetAttribute('AbilityCooldownRemaining')==20)
tower:SetAttribute('AbilityCooldownRemaining',0)
selectedTower=nil;beginBountyAbility(tower,true);render:Fire()
assert(bountyPlacementActive and selecting,'hotbar bounty incorrectly required the upgrade selection')
selectedTower=tower;render:Fire();assert(not bountyPlacementActive,'opening upgrade UI failed to cancel hotbar bounty aiming')
print('Bounty: invalid targets free, server cooldown acceptance, cancellation cleanup and client cooldown starts only after success passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
