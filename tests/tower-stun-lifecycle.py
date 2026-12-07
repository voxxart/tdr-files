"""Execute the actual tower stun hooks, including adverse visual and marker races."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/ServerScriptService/Main/TowerServer.luau').read_text()
s=s[s.index('local StunHooks ='):s.index('-- ============================================================\n-- FARM')]
code=r'''
local function signal()
 local s={F={}}
 function s:Connect(fn) local c={Live=true};self.F[c]=fn;function c:Disconnect() self.Live=false end;return c end
 function s:Fire(...) for c,fn in self.F do if c.Live then fn(...) end end end
 return s
end
local function node(kind,name)
 local n={Name=name,Class=kind,Children={},Attributes={},ChildAdded=signal(),ChildRemoved=signal(),Destroying=signal(),Changed=signal()}
 function n:IsA(k) return self.Class==k end
 function n:FindFirstChild(k) for _,c in self.Children do if c.Name==k then return c end end end
 function n:GetChildren() return table.clone(self.Children) end
 function n:GetPropertyChangedSignal() return self.Changed end
 function n:SetAttribute(k,v) self.Attributes[k]=v end
 function n:GetAttribute(k) return self.Attributes[k] end
 function n:Destroy()
  self.Destroying:Fire()
  local p=self.Parent;self.Parent=nil
  if p and p.Children then
   local i=table.find(p.Children,self);if i then table.remove(p.Children,i) end
   p.ChildRemoved:Fire(self)
  end
 end
 return n
end
local function add(p,n) n.Parent=p;table.insert(p.Children,n);p.ChildAdded:Fire(n);return n end
local world=node('Folder','Towers')
local tower=node('Model','Tower');tower.Parent=world
local config=add(tower,node('Folder','Config'))
local initial=add(config,node('NumberValue','Stunned'));initial.Value=2
local time=0
local os_clock=function() return time end
local math_max,math_huge=math.max,math.huge
local safeGameSpeed=function() return 1 end
local shield=false
local hasActiveTowerStunShield=function() return shield end
local consumeTowerStunShields=function() shield=false end
local deferred={};local task_defer=function(f) table.insert(deferred,f) end
local fxFails=false
local head={Parent=true};local fx={Parent=true}
local ensureDizzy=function() if fxFails then error('broken skin VFX') end;return fx,head end
local moveFxToHead=function() error('VFX update failure') end
local destroyOurFx=function() if fxFails then error('VFX cleanup failure') end end
local StunState={}
local clearTowerStun
local ShieldDamageStunGuards={}
local function getHeadPart() return head end
local StunLifetime={Track=function() end}
local heartbeat=signal()
local RunService={Heartbeat=heartbeat}
local TowersFolderWS=world
add(world,tower) -- Only one tower in the startup snapshot.
'''+s+r'''
assert(config:GetAttribute('StunnedUntil')==2)
time=1;initial.Value=5;initial.Changed:Fire()
assert(config:GetAttribute('StunnedUntil')==6,'pre-existing marker did not refresh')
config:SetAttribute('StunnedUntil',nil) -- Another script cannot orphan owned expiry.
time=7;heartbeat:Fire()
assert(not config:FindFirstChild('Stunned') and not StunState[config])
fxFails=true
time=10
local a=node('NumberValue','Stunned');a.Value=2;add(config,a)
local b=node('NumberValue','Stunned');b.Value=4;add(config,b)
assert(config:GetAttribute('StunnedUntil')==14)
a:Destroy()
assert(StunState[config] and config:GetAttribute('StunnedUntil')==14,'removing duplicate orphaned remaining stun')
time=15;heartbeat:Fire()
assert(not config:FindFirstChild('Stunned') and config:GetAttribute('StunnedUntil')==nil,'visual failure stranded marker')
local z=node('IntValue','Stunned');z.Value=0;add(config,z);heartbeat:Fire();assert(not z.Parent)
local nan=node('NumberValue','Stunned');nan.Value=0/0;add(config,nan);heartbeat:Fire();assert(not nan.Parent)
shield=true
local blocked=node('NumberValue','Stunned');blocked.Value=5;add(config,blocked)
local fresh=node('NumberValue','Stunned');fresh.Value=3;add(config,fresh)
for _,f in deferred do f() end
assert(not blocked.Parent and fresh.Parent==config and StunState[config],'shield callback erased newer stun')
time=20;heartbeat:Fire();assert(not fresh.Parent)
local one=node('NumberValue','Stunned');one.Value=1;add(config,one)
local two=node('NumberValue','Stunned');two.Value=1;add(config,two)
time=22;heartbeat:Fire();assert(not one.Parent and not two.Parent)
assert(next(StunState)==nil)
config:Destroy();assert(StunHooks[config]==nil,'hook connections retained after destruction')
print('Tower stun lifecycle: existing refresh, marker races, VFX failure, duplicate cleanup, invalid durations, shield race and destruction passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
