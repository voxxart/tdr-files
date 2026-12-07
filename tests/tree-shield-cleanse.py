"""Exercise actual Tree HP protection, shield registry and tower stun lifecycle together."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
tower=(root/'Tower Defense R/ServerScriptService/Main/TowerServer.luau').read_text()
registry=tower[tower.index('local clearTowerStun\n'):tower.index('local function unregisterTowerRegen(')]
stuns=tower[tower.index('local StunHooks ='):tower.index('-- ============================================================\n-- FARM')]
tree=(root/'Tower Defense R/ServerScriptService/TowerSystem/Supports/Tree.luau').read_text()
a=tree.index('\t\t\tdata.consumeCallback = function(');b=tree.index('\n\n\t\t\t-- ====================================================',a)
callback=tree[a:b]
a=tree.index('\t\t\ttable.insert(data.conns, scope:Connect(hp:GetPropertyChangedSignal("Value")');b=tree.index('\n\n\t\t\t-- No Config.ChildAdded',a)
protection=tree[a:b]
code=r'''
local deferSignals=false;local engineQueue={}
local function signal()
 local s={Connections={}}
 function s:Connect(fn) local c={Connected=true,Fn=fn,Disconnect=function(self) self.Connected=false end};table.insert(self.Connections,c);return c end
 function s:Fire(...)
  for _,c in table.clone(self.Connections) do if c.Connected then
   if deferSignals then table.insert(engineQueue,{Connection=c,Args=table.pack(...)}) else c.Fn(...) end
  end end
 end
 return s
end
local function node(kind,name)
 local n={Class=kind,Name=name,Children={},Attributes={},ChildAdded=signal(),ChildRemoved=signal(),Destroying=signal(),Changed=signal()}
 function n:IsA(kind) return self.Class==kind end
 function n:GetChildren() return table.clone(self.Children) end
 function n:FindFirstChild(name) for _,c in self.Children do if c.Name==name then return c end end end
 function n:GetPropertyChangedSignal() return self.Changed end
 function n:GetAttribute(name) return self.Attributes[name] end
 function n:SetAttribute(name,value) self.Attributes[name]=value end
 function n:Destroy()
  self.Destroying:Fire();local parent=self.Parent;self.Parent=nil
  if parent then for i,v in parent.Children do if v==self then table.remove(parent.Children,i);break end end;parent.ChildRemoved:Fire(self) end
 end
 return n
end
local function add(parent,child) child.Parent=parent;table.insert(parent.Children,child);parent.ChildAdded:Fire(child);return child end
local world=node('Folder','Towers')
local target=add(world,node('Model','Target'));local config=add(target,node('Folder','Config'))
local hp={Value=100,Changed=signal(),GetPropertyChangedSignal=function(self) return self.Changed end}
local mx={Value=100}
local now=10
local os_clock=function() return now end
local math_max,math_min,math_huge=math.max,math.min,math.huge
local safeGameSpeed=function() return 1 end
local deferred={}
local task_defer=function(fn) table.insert(deferred,fn) end
local function flush() while #deferred>0 do table.remove(deferred,1)() end end
local head={Parent=true};local fx
local createdFX=0;local failFX=false
local getHeadPart=function() return head end
local ensureDizzy=function()
 if failFX then error('broken effect') end
 if not fx or not fx.Parent then fx={Parent=true};createdFX+=1 end
 return fx,head
end
local destroyOurFx=function() if failFX then error('broken VFX cleanup') end;if fx then fx.Parent=nil end end
local moveFxToHead=function() end
local StunState={}
local StunLifetime={Track=function() end}
local heartbeat=signal();local RunService={Heartbeat=heartbeat};local TowersFolderWS=world
local warn=function() error('unexpected shield callback failure') end
'''+registry+'\n'+stuns+r'''
local function stun(duration,kind)
 local marker=node(kind or 'NumberValue','Stunned');marker.Value=duration;add(config,marker);return marker
end
local function shield()
 local t=target
 local shieldedTowers={}
 local data={lastHP=hp.Value,restoringHP=false,conns={}}
 shieldedTowers[t]=data
 local function removeShield(tower)
  local current=shieldedTowers[tower];if not current then return end
  unregisterTowerStunShield(tower,current.consumeCallback)
  shieldedTowers[tower]=nil
  for _,connection in current.conns do connection:Disconnect() end
 end
 local scope={Connect=function(_,event,fn) return event:Connect(fn) end}
'''+callback+'\n'+protection+r'''
 return {Active=function() return shieldedTowers[t]~=nil end,Remove=function() removeShield(t) end}
end
local function hit(amount,stunDuration)
 hp.Value=math.max(0,hp.Value-amount);hp.Changed:Fire()
 if stunDuration then return stun(stunDuration) end
end
-- Cleansing existing duplicates, stale ability deadlines and owned VFX on damage break.
local first=stun(8);local second=stun(10,'IntValue')
local disabled=add(config,node('BoolValue','Disabled'));disabled.Value=true
local a,b=shield(),shield()
local beforeFX=createdFX
local blocked=hit(90,7)
assert(hp.Value==100 and not a.Active() and not b.Active(),'damage must still be absorbed and overlapping shields consumed')
assert(not first.Parent and not second.Parent and not StunState[config] and config:GetAttribute('StunnedUntil')==nil,'shield break must clear every old stun and deadline')
assert(not fx.Parent and createdFX==beforeFX,'the blocked hit must not add stun visuals')
assert(disabled.Parent==config and disabled.Value,'cleansing stun must not remove unrelated Disabled state')
flush();assert(not blocked.Parent and not config:FindFirstChild('Stunned'))
-- Damage dispatch guard is short-lived; an actual later attack still stuns.
local later=stun(4);assert(later.Parent==config and config:GetAttribute('StunnedUntil')==14)
now=15;heartbeat:Fire();assert(not later.Parent)
-- Pure stun hits consume the shield, cleanse previous stuns and block the new marker.
local old=stun(20);local c=shield();local blockedStun=stun(5)
assert(not hasActiveTowerStunShield(target) and not old.Parent and not blockedStun.Parent and not StunState[config])
local fresh=stun(3);flush();assert(fresh.Parent==config and config:GetAttribute('StunnedUntil')==18,'stun-only break must not erase a later unshielded attack')
now=19;heartbeat:Fire();assert(not fresh.Parent)
-- Stun-first boss hits must also absorb their following damage, without absorbing a second hit.
local stunFirst,stunFirstOther=shield(),shield();local stunMarker=stun(7)
assert(not hasActiveTowerStunShield(target) and hasTowerShieldDamageProtection(target) and not stunMarker.Parent)
hit(90);assert(hp.Value==100 and not stunFirst.Active() and not stunFirstOther.Active(),'stun-first attack bypassed HP protection')
hit(10);assert(hp.Value==90,'a broken shield absorbed another damage hit')
flush();hp.Value=100
-- Attribute-only stale stun and failed visual cleanup cannot prevent cleansing.
config:SetAttribute('StunnedUntil',999)
local d=shield();failFX=true;hit(10);assert(hp.Value==100 and config:GetAttribute('StunnedUntil')==nil and not d.Active());flush();failFX=false
-- Removing a provider/visual is not a shield hit and must not cleanse unrelated stuns.
local existing=stun(9);local e=shield();e.Remove();assert(existing.Parent==config and StunState[config]);clearStunNow(config)
-- Deferred deletion of a blocked marker must not delete a later valid refresh of that same marker.
local f=shield();local reused=hit(10,5)
assert(ShieldDamageStunGuards[config])
table.remove(deferred,1)() -- End the damage dispatch before the blocked marker's cleanup.
assert(not ShieldDamageStunGuards[config])
reused.Value=6;reused.Changed:Fire();flush()
assert(reused.Parent==config and StunState[config] and config:GetAttribute('StunnedUntil')==25)
now=26;heartbeat:Fire();assert(not reused.Parent)
-- Deferred engine signal delivery must also cleanse a stun parented before the HP callback runs.
local beforeDeferred=stun(20);local g=shield();deferSignals=true
local queuedStun=hit(80,5)
while #engineQueue>0 do local event=table.remove(engineQueue,1);if event.Connection.Connected then event.Connection.Fn(table.unpack(event.Args,1,event.Args.n)) end end
flush();deferSignals=false
assert(hp.Value==100 and not beforeDeferred.Parent and not queuedStun.Parent and not g.Active() and not StunState[config])
local afterDeferred=stun(2);assert(afterDeferred.Parent==config and config:GetAttribute('StunnedUntil')==28)
now=29;heartbeat:Fire();assert(not afterDeferred.Parent)
print('Tree shield: damage plus stun blocked, old/duplicate/attribute stuns cleansed, owned FX removed, multiple shields, later stuns preserved, VFX failure and provider removal passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
