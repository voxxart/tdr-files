"""Execute device gating and cursor coordinates from the actual placement helper."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/StarterGui/GameGui/GameController.client.luau').read_text()
a=s.index('local function updatePlacementControls(');b=s.index('local function towerAbilityStunned(',a)
helper=s[a:b]
code=r'''
local placementControls={AbsoluteSize={Y=80},Visible=false}
local gui={DesktopControls={Visible=false},IgnoreGuiInset=false,AbsoluteSize={X=800,Y=600}}
local mouse={X=400,Y=250}
local UserInputService={TouchEnabled=false,KeyboardEnabled=true,MouseEnabled=true,GetMouseLocation=function() return mouse end}
local Vector2={zero={X=0,Y=0}}
local placementGuiService={GetGuiInset=function() return {X=0,Y=36} end}
local UDim2={fromOffset=function(x,y) return {X=x,Y=y} end}
'''+helper+r'''
updatePlacementControls(true)
assert(placementControls.Visible and not gui.DesktopControls.Visible)
assert(placementControls.Position.X==406 and placementControls.Position.Y==274)
mouse.X=500;updatePlacementControls(true);assert(placementControls.Position.X==506)
updatePlacementControls(false);assert(not placementControls.Visible and not gui.DesktopControls.Visible)
UserInputService.TouchEnabled=true;UserInputService.KeyboardEnabled=false;UserInputService.MouseEnabled=false
updatePlacementControls(true);assert(gui.DesktopControls.Visible and not placementControls.Visible)
updatePlacementControls(false);assert(not gui.DesktopControls.Visible)
-- A touch-capable computer with a keyboard/mouse retains desktop behavior.
UserInputService.KeyboardEnabled=true;UserInputService.MouseEnabled=true
gui.IgnoreGuiInset=true
updatePlacementControls(true);assert(placementControls.Visible and placementControls.Position.Y==310)
mouse.Y=0;updatePlacementControls(true);assert(placementControls.Position.Y==60)
mouse.Y=600;updatePlacementControls(true);assert(placementControls.Position.Y==556)
mouse.Y=1000;updatePlacementControls(true);assert(not placementControls.Visible)
mouse.Y=250;mouse.X=-20;updatePlacementControls(true);assert(not placementControls.Visible)
mouse.X=500;updatePlacementControls(true);assert(placementControls.Visible and placementControls.Position.X==506)
print('Placement controls: desktop/mobile visibility, cancellation, cursor right offset, GUI inset and vertical bounds passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
