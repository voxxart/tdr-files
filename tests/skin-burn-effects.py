"""Run skin burn presentation with repeated hits, mixed skins and removal."""
from pathlib import Path
import subprocess, tempfile
root=Path(__file__).resolve().parents[1]
source=(root/'Tower Defense R/ReplicatedStorage/GameModules/SkinBurnEffects.luau').read_text()
code=r'''
local heartbeat
local game={GetService=function() return {Heartbeat={Connect=function(_,fn) heartbeat=fn end}} end}
local time=0
local os={clock=function() return time end}
local made={}
local function template(name)
 local t={}
 function t:IsA(kind) return kind=='ParticleEmitter' end
 function t:Clone()
  local e={Name=name}
  function e:Destroy() self.Parent=nil;self.Dead=true end
  table.insert(made,e)
  return e
 end
 return t
end
local function folder(children)
 return {FindFirstChild=function(_,name) return children[name] end}
end
local particles=folder({TowerVFX=folder({Flamethrower=folder({Default=template('Default'),Golden=template('Golden')})}),Burn=template('Legacy')})
local hitbox={}
local enemy=folder({Hitbox=hitbox});enemy.Parent=true
local function tower(skin) return {GetAttribute=function() return skin end} end
local effects=(function()
'''+source+r'''
end)()
effects.Apply(particles,tower('Default'),enemy,5)
local first=made[1]
assert(first.Parent==hitbox and first.Enabled)
time=2
for i=1,200 do effects.Apply(particles,tower('Default'),enemy,5) end
assert(#made==1,'same-skin hits cloned duplicate fire')
effects.Apply(particles,tower('Golden'),enemy,3)
assert(#made==2 and made[2].Name=='Golden')
effects.Apply(particles,tower('Missing'),enemy,4)
assert(#made==2,'fallback duplicated default fire')
time=5;heartbeat(.1)
assert(made[2].Dead and first.Parent==hitbox,'separate skins did not expire independently')
time=6;heartbeat(.1);assert(first.Parent==hitbox,'refresh shortened existing lifetime')
time=7;heartbeat(.1);assert(first.Dead)
effects.Apply(particles,tower('Golden'),enemy,100)
enemy.Parent=nil;heartbeat(.1);assert(made[3].Dead,'dead enemy retained emitter')
effects.Apply(particles,tower('Default'),enemy,5);assert(#made==3)
local other=folder({Hitbox={}});other.Parent=true
effects.Apply(folder({Burn=template('Legacy')}),nil,other,1)
assert(made[4].Name=='Legacy')
time=8;heartbeat(.1);assert(made[4].Dead)
print('Skin burn effects: deduplication, independent skins, refresh, fallback and enemy cleanup passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush()
 subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
