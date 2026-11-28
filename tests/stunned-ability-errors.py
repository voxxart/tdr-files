"""Exercise stun feedback even when a disabled ability cannot fire Activated."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/StarterGui/GameGui/GameController.client.luau').read_text()
a=s.index('local lastAbilityStunError=');b=s.index('\nhoverGui.Active',a);reject=s[a:b]
a=s.index('local function rejectStunnedAbilityAtPointer(');b=s.index('UserInputService.InputBegan:Connect(function(input, processed)',a);pointer=s[a:b]
code=r'''
local time=0;local os={clock=function() return time end}
local shown={}
local displayAbilityError=function(text) table.insert(shown,text) end
local stunned=true
local towerAbilityStunned=function() return stunned end
local cfg={FindFirstChild=function(_,name) if name=='Owner' then return {Value='Owner'} end end}
local selectedTower={FindFirstChild=function() return cfg end}
local plr={Name='Owner'}
local abilities={}
local button={Parent=abilities,Visible=true,Active=false,Interactable=false,IsA=function(_,k) return k=='GuiButton' end}
local overlay={Parent=button}
local hits={overlay}
local playerGui={GetGuiObjectsAtPosition=function(_,x,y) assert(x==100 and y==200);return hits end}
local gui={FindFirstAncestorWhichIsA=function() return playerGui end}
local upgradeGui={TowerStats={Abilities=abilities}}
local Enum={UserInputType={MouseButton1=1,Touch=2}}
local UserInputService={GetMouseLocation=function() return {X=100,Y=200} end}
'''+reject+pointer+r'''
assert(rejectStunnedAbilityAtPointer({UserInputType=1}))
assert(shown[1]=='Cannot use ability while tower is stunned!')
assert(rejectStunnedAbilityAtPointer({UserInputType=1}) and #shown==1,'duplicate feedback spam')
time=0.6
assert(rejectStunnedAbilityAtPointer({UserInputType=2,Position={X=100,Y=200}}) and #shown==2)
hits={{Parent=nil}};time=1.2
assert(not rejectStunnedAbilityAtPointer({UserInputType=1}) and #shown==2)
hits={overlay};stunned=false
assert(not rejectStunnedAbilityAtPointer({UserInputType=1}) and #shown==2)
print('Stunned ability feedback: disabled button hit, exact error, mouse/touch, deduplication and non-ability/recovery checks passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
