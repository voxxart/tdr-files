"""Run real shared lightning helpers concurrently to verify Doombringer-only red tint."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
source=(root/'Tower Defense R/StarterPlayer/StarterPlayerScripts/Towers/Reaper.client.luau').read_text()
a=source.index('local CONFIG = {');config=source[a:source.index('\n}',a)+2]
def helper(name):
 a=source.index('local function '+name+'(')
 return source[a:source.index('\nend\n',a)+5]
code='local engine=(function()\n'+(root/'tests/fixtures/settings-engine.luau').read_text()+'\nend)()\n'
code+='local geometry=(function()\n'+(root/'tests/fixtures/projectile-engine.luau').read_text()+'\nend)()(engine)\n'
code+=r'''
local Vector3,CFrame,Color3,Instance,Enum=geometry.Vector3,geometry.CFrame,geometry.Color3,geometry.Instance,geometry.Enum
Enum.EasingStyle={Quad=1}
local TweenInfo={new=function(...) return {...} end}
local workspace=geometry.Node('Workspace','Workspace')
local TweenService={Create=function() return {Play=function() end} end}
local Debris={AddItem=function() end}
local bolts={}
local LightningBolt={new=function()
 local bolt={Destroy=function(self) self.Destroyed=true end};table.insert(bolts,bolt);return bolt
end}
local sounds=0
local function PlayLightningSound() sounds+=1 end
local time=0;local queued={}
local task={delay=function(seconds,fn) table.insert(queued,{At=time+seconds,Fn=fn}) end}
'''+config+'\n'+'\n'.join(helper(n) for n in ['createAttachment','createImpact','createBranches','LightningStrike'])+r'''
local red=CONFIG.DoombringerColor;local blue=CONFIG.MainColor
assert(red.R==1 and red.G==0 and red.B==0,'Doombringer color is not pure red')
assert(blue.R==0 and blue.B==1 and CONFIG.ImpactColor.B==1,'Reaper default color changed')
LightningStrike(Vector3.new(1,0,0),1.5,red)
LightningStrike(Vector3.new(2,0,0),1)
assert(bolts[1].Color==red and bolts[2].Color==blue)
while true do
 local best,index
 for i,job in queued do if job.At<=.2 and (not best or job.At<best.At) then best,index=job,i end end
 if not best then break end
 table.remove(queued,index);time=best.At;best.Fn()
end
assert(#bolts==16 and sounds==2)
for i=3,9 do assert(bolts[i].Color==red,'red strike branches stayed blue') end
for i=10,16 do assert(bolts[i].Color==blue,'red strike changed another strike branches') end
local impacts=workspace:GetChildren();assert(#impacts==2)
assert(impacts[1].Color==red and impacts[1]:FindFirstChildWhichIsA('PointLight').Color==red,'red impact orb/light stayed blue')
assert(impacts[2].Color==CONFIG.ImpactColor and impacts[2]:FindFirstChildWhichIsA('PointLight').Color==CONFIG.ImpactColor)
assert(CONFIG.MainColor==blue and CONFIG.ImpactColor.B==1,'asynchronous red effect mutated shared defaults')
print('Doombringer lightning passed: real red bolt, branches, impact and light; simultaneous Reaper blue effects retain their original colors')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
