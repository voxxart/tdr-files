"""Client explosions cannot strand local stuns; independent server overlaps expire."""
from pathlib import Path
import subprocess, tempfile
root = Path(__file__).resolve().parents[1]
client = root / 'Tower Defense R/StarterPlayer/StarterPlayerScripts'
# Client-created gameplay markers cannot be removed by replicated server destruction.
for path in client.rglob('*.luau'):
    text = path.read_text()
    assert not __import__('re').search(r'\.Name\s*=\s*[\'\"]Stunned[\'\"]', text), path
lifetime = (root / 'Tower Defense R/ServerScriptService/TowerSystem/StunLifetime.luau').read_text()
code = r'''
local now=0
local tick
local game={GetService=function() return {Heartbeat={Connect=function(_,fn) tick=fn end}} end}
local os={clock=function() return now end}
local workspace={Info={GameSpeed={Value=1}}}
local config={Parent=true,Attributes={}}
function config:FindFirstChild() return nil end
function config:SetAttribute(k,v) self.Attributes[k]=v end
local Instance={new=function()
 local marker={}
 function marker:Destroy() self.Parent=nil end
 return marker
end}
local lifetime=(function()
''' + lifetime + r'''
end)()
local first=lifetime.Apply(config,3)
now=1
local second=lifetime.Apply(config,5)
local third=lifetime.Apply(config,2)
-- No enemy object or source task survives; only the tower owns these deadlines.
now=3;tick()
assert(not first.Parent and not third.Parent and second.Parent==config)
now=5.9;tick();assert(second.Parent==config)
now=6;tick();assert(not second.Parent)
now=7;tick();assert(config.Attributes.StunnedUntil==nil)
print('Duplicate stun regression: client marker prohibition and independent overlapping expiry passed')
'''
with tempfile.NamedTemporaryFile(mode='w', suffix='.luau') as f:
    f.write(code); f.flush()
    subprocess.run(['/workspace/tools/luau-0.745/luau', f.name], check=True)
