"""Execute actual Reaper readiness/input guards, including disable during a hold."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/StarterGui/GameGui/GameController.client.luau').read_text()
ready=s[s.index('local function reaperAbilityReady('):s.index('local abilityStateConnections=')]
press=s[s.index('local function cancelReaperPress('):s.index('-- The player can release outside the button;')]
a=s.index('\t\tlocal function applyState()');b=s.index('\n\t\ttable.insert(abilityStateConnections,config.DescendantAdded',a)
state=s[a:b]
code=r'''
local function node(children)
 local n={Parent=true,Attributes={}}
 for k,v in children or {} do n[k]=v end
 function n:FindFirstChild(k) return self[k] end
 function n:GetAttribute(k) return self.Attributes[k] end
 function n:IsA(k) return k=='BoolValue' end
 return n
end
local GameWrapUp=false
local workspace={Towers={}}
local plr={Name='Owner'}
local REAPER_REQUIREMENT_NAMES={SkeletonHoard='Skeleton'}
local stunned=false
local towerAbilityStunned=function() return stunned end
local rejectStunnedAbility=function() return stunned end
local selectedTower=node({Config=node({Owner={Value='Owner'},Health=node({HealthValue={Value=100}}),Reaper=node({Skeleton=node({Value=true})})})})
selectedTower.Parent=workspace.Towers
local button=node({Name='SkeletonHoard',Visible=true,Active=true,Interactable=true,Disabled={Visible=false},Locked={Visible=false},Cooldown=node({Visible=false,Count={Text=''}})})
local config=selectedTower.Config
local Players={LocalPlayer=plr}
local thisSelection,currentSelectionId=1,1
local abilities={'SkeletonHoard'}
local abilitiesFolder={SkeletonHoard=button}
local currentReaperPress
local requests={}
local reaperSpawnEvent={FireServer=function(_,_,_,action) table.insert(requests,action) end}
local hideReaperHoldIndicator=function() end
local getReaperHoldIndicator=function() return {} end
local Enum={UserInputType={MouseButton1=1,Touch=2}}
local jobs={};local task={delay=function(_,f) table.insert(jobs,f) end}
local REAPER_PROGRESS_DELAY=0.1
'''+ready+press+state+r'''
local function refreshState() applyState();updateReaperButtonState(selectedTower,button) end

local input={UserInputType=1}
assert(canRequestReaper(selectedTower,button))
refreshState()
assert(not button.Disabled.Visible and button.Active)
selectedTower.Config.DISABLED={};refreshState()
assert(button.Disabled.Visible and not button.Active and not button.Interactable)
selectedTower.Config.DISABLED=nil;refreshState()
assert(not button.Disabled.Visible and button.Active,'disable overlay did not recover')
stunned=true;refreshState()
assert(not button.Disabled.Visible and not button.Active)
stunned=false;refreshState()
assert(not button.Disabled.Visible and button.Active)
selectedTower.Attributes.ReaperSpawnHardCooldown=3;refreshState()
assert(button.Cooldown.Visible and not button.Disabled.Visible and not button.Active)
selectedTower.Attributes.ReaperSpawnHardCooldown=nil;refreshState()
assert(not button.Cooldown.Visible and not button.Disabled.Visible and button.Active)
-- Presence must disable regardless of marker.Value or cooldown state.
selectedTower.Config.DISABLED={Value=false};refreshState()
assert(button.Disabled.Visible and not button.Interactable and not canRequestReaper(selectedTower,button))
selectedTower.Attributes.ReaperSpawnHardCooldown=5;refreshState()
assert(button.Disabled.Visible and button.Cooldown.Visible)
selectedTower.Attributes.ReaperSpawnHardCooldown=0;refreshState()
assert(button.Disabled.Visible and not button.Cooldown.Visible and not button.Active)
updateReaperButtonState(selectedTower,button)
assert(button.Disabled.Visible,'cooldown updater hid the marker-controlled overlay')
selectedTower.Config.DISABLED=nil;refreshState()
assert(not button.Disabled.Visible and button.Active)
selectedTower.Config.DISABLED={Value=false};refreshState()
assert(button.Disabled.Visible and not button.Active)
selectedTower.Config.DISABLED=nil;refreshState()

local cfg=selectedTower.Config
cfg.DISABLED={};beginReaperPress(button,input);assert(#requests==0)
cfg.DISABLED=nil
stunned=true;beginReaperPress(button,input);assert(#requests==0);stunned=false
selectedTower.Attributes.ReaperSpawnSoftCooldown=5;beginReaperPress(button,input);assert(#requests==0)
selectedTower.Attributes.ReaperSpawnSoftCooldown=nil
selectedTower.Attributes.ReaperSummoning=true;beginReaperPress(button,input);assert(#requests==0)
selectedTower.Attributes.ReaperSummoning=nil
cfg.Reaper.Skeleton.Value=false;beginReaperPress(button,input);assert(#requests==0)
cfg.Reaper.Skeleton.Value=true
button.Disabled.Visible=true;beginReaperPress(button,input);assert(#requests==0)
button.Disabled.Visible=false;button.Interactable=false;beginReaperPress(button,input);assert(#requests==0)
button.Interactable=true;beginReaperPress(button,input);assert(requests[1]=='Press')
cfg.DISABLED={};jobs[1]()
assert(requests[2]=='Cancel' and currentReaperPress==nil,'disabled hold was not cancelled')
print('Reaper buttons: disabled/stun/cooldown/cast/unlock/overlay/input gating and mid-hold cancellation passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
