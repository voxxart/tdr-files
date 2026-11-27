"""Execute the airstrike explosion as a visual-only effect without tower access."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/StarterPlayer/StarterPlayerScripts/NoobModeAbilitiesVFX.client.luau').read_text()
s=s[s.index('local function Explode('):s.index('NoobicusAirstrike.OnClientEvent:Connect')]
code=r'''
local explosion={Inner={Attachment={},Explosion={Play=function() end}},Outer={}}
local destroyed=false
function explosion:Destroy() destroyed=true end
for _,name in {'Embers','Fire','Smoke','Streaks'} do explosion.Inner.Attachment[name]={Emit=function() end} end
local ReplicatedStorage={Particle={Explosion={Clone=function() return explosion end}}}
local workspace={Visual={}} -- Intentionally no Towers folder: visuals must not touch gameplay.
local game={Players={LocalPlayer={VFX={Value='High'}}}}
local TweenService={Create=function() return {Play=function() end,Completed={Wait=function() end}} end}
local TweenInfo={new=function() return {} end}
local Enum={EasingStyle={Cubic=1},EasingDirection={Out=1}}
local Vector3={new=function(...) return {...} end}
local task={wait=function() end}
local Instance={new=function() error('presentation must not create gameplay values') end}
'''+s+r'''
local captured={}
Explode(captured,8.5)
assert(destroyed and explosion.Inner.CFrame==captured and explosion.Outer.CFrame==captured)
assert(explosion.Inner.Transparency==1 and explosion.Outer.Transparency==1)
print('Airstrike presentation: captured transform, visual cleanup and no local tower/stun state passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
