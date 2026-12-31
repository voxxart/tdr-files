"""Run the actual tracer pool under deterministic vector/renderer mocks."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
source=(root/'Tower Defense R/ReplicatedStorage/GameModules/BulletTracers.luau').read_text()
code='local source=[====['+source+']====]\n'+r'''
local vec
local mt={}
vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)},mt) end
mt.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
mt.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
mt.__div=function(a,b) return vec(a.X/b,a.Y/b,a.Z/b) end
mt.__mul=function(a,b) return vec(a.X*b,a.Y*b,a.Z*b) end
local partsCreated=0
local batches=0
local world={BulkMoveTo=function(_,parts,frames)
 batches+=1; assert(#parts==#frames)
 for index,part in parts do part.CFrame=frames[index] end
end}
local rot={}
setmetatable(rot,{__add=function(_,p) return {Position=p} end})
local environment=setmetatable({
 Instance={new=function(kind)
  if kind=='Part' then partsCreated+=1 end
  return {Destroy=function(self) self.Destroyed=true end}
 end},Vector3={new=vec,zero=vec(0,0,0)},CFrame={lookAt=function() return {Rotation=rot,RightVector=vec(0,0,1),UpVector=vec(0,1,0)} end},
 Enum={Material={Neon=1,SmoothPlastic=2},BulkMoveMode={FireCFrameChanged=1}},Color3={fromRGB=function(...) return {...} end}
},{__index=getfenv()})
local chunk=assert(loadstring(source)); setfenv(chunk,environment)
local Tracers=chunk(); local pool=Tracers.new(world)
local from,to=vec(0,0,0),vec(100,0,0)
assert(not pool:Emit(from,from) and partsCreated==0)
for i=1,64 do assert(pool:Emit(from,to)) end
assert(not pool:Emit(from,to) and partsCreated==64)
local first=pool.Active[1].Direction
local varied=false
for _,record in pool.Active do
 local endpoint=record.From+record.Direction*record.Distance
 local error=endpoint-to
 assert(error.Magnitude<=Tracers.Settings.MaxSpread+0.00001,'spread must remain bounded')
 if record.Direction.Y~=first.Y or record.Direction.Z~=first.Z then varied=true end
 assert(record.Part.Material==2 and record.Part.Transparency==0.12)
end
assert(varied,'shots should have different cosmetic spread')
pool:Step(0.01,1,false)
assert(batches==1 and #pool.Active==64)
local part=pool.Active[1].Part
local x=part.CFrame.Position.X
assert(x>0 and x<100 and not part.CanCollide and not part.CanTouch and not part.CanQuery)
pool:Step(0.1,0,false); assert(part.CFrame.Position.X==x,'pause must freeze flight')
pool:Step(0.2,1,false); assert(#pool.Active==0 and #pool.Free==64)
assert(pool:Emit(from,to) and partsCreated==64,'expired parts must be reused')
pool:Clear(); assert(#pool.Active==0 and #pool.Free==64 and part.Transparency==1)
pool:Step(0.01,1,true); assert(pool.Tokens==3,'low VFX reduces emission rate')
pool:Clear()
-- Sustain a large event burst while respecting both the allocation and token bounds.
local attempts,accepted=0,0
for frame=1,240 do
 pool:Step(1/60,1,false)
 for shot=1,200 do attempts+=1; if pool:Emit(from,to) then accepted+=1 end end
 assert(#pool.Active<=Tracers.Settings.MaxActive and pool.Created<=Tracers.Settings.MaxActive)
end
assert(attempts==48000 and accepted<attempts and partsCreated<=256)
pool:Clear()
for _,r in pool.Free do assert(r.Part.Transparency==1) end
pool:Destroy(); assert(pool.Folder.Destroyed and #pool.Free==0)
print('Bullet tracer checks passed: bounded burst/allocation, reuse, batched movement, pause, low VFX, match cleanup; 48000 synthetic emissions (not a Studio benchmark)')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code); f.flush()
 subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
client=(root/'Tower Defense R/StarterPlayer/StarterPlayerScripts/TowerBullets.client.luau').read_text()
code='local source=[====['+client+']====]\n'+r'''
local function signal()
 local s={Callbacks={}}
 function s:Connect(fn) local c={Connected=true,Fn=fn}; function c:Disconnect() self.Connected=false end; table.insert(self.Callbacks,c); return c end
 function s:Fire(...) for _,c in self.Callbacks do if c.Connected then c.Fn(...) end end end
 return s
end
local function node(class)
 local n={Class=class,Parent=true,Instance=true}
 function n:IsA(k) return self.Class==k end
 function n:FindFirstChild(k) return self[k] end
 function n:WaitForChild(k) return assert(self[k],k) end
 function n:GetAttribute(k) return self[k] end
 function n:IsDescendantOf(parent) return self.Tower==parent end
 return n
end
local vmt={__sub=function(a,b) return setmetatable({X=a.X-b.X},{__index={Dot=function(self,other) return self.X*other.X end}}) end}
local function pos(x) return setmetatable({X=x},vmt) end
local events={AnimateTower={OnClientEvent=signal()}}
local render=signal(); local destroyed=signal()
local info={GameRunning={Value=true,Changed=signal()},Message={Value='',Changed=signal()},GameSpeed={Value=1}}
local towers={ChildRemoved=signal()}
local world=node('Workspace'); world.Info=info; world.Towers=towers; world.CurrentCamera={CFrame={Position=pos(0)}}
local pool={Tokens=64,Active={},Emissions=0,ClearCount=0,Origins={}}
function pool:Emit(from,to) self.Emissions+=1; self.LastFrom=from; self.LastTo=to;table.insert(self.Origins,from) end
function pool:Step(_,_,low) self.Low=low end
function pool:Clear() self.ClearCount+=1; table.clear(self.Active) end
function pool:Destroy() self.Destroyed=true end
local player=node('Player'); player.VFX={Value='Low'}
local modules=node('Folder'); modules.CombatProfiles='profiles'; modules.BulletTracers='pool'
local rep={GameModules=modules,Events=node('Folder')}; rep.Events.AnimateTower=events.AnimateTower
local env=setmetatable({workspace=world,script={Destroying=destroyed},typeof=function(v) return type(v)=='table' and v.Instance and 'Instance' or type(v) end,
 game={GetService=function(_,name) if name=='ReplicatedStorage' then return rep elseif name=='Players' then return {LocalPlayer=player} else return {RenderStepped=render} end end},
 require=function(id) if id=='profiles' then return {Resolve=function(_,kind) return kind end} end; return {new=function() return pool end,Settings={MaxDistance=350,MaxActive=256}} end
},{__index=getfenv()})
local chunk=assert(loadstring(source)); setfenv(chunk,env); chunk()
local tower=node('Model'); tower.Parent=towers; tower.Config=node('Folder'); tower.Config.DamageType={Value='Bullet'}
local weapon=node('Model'); local handle=node('BasePart'); handle.Tower=tower; handle.Position=pos(5); weapon.Handle=handle; tower.Weapon=weapon
local target=node('Model'); target.HumanoidRootPart=node('BasePart'); target.HumanoidRootPart.Position=pos(50)
local event=events.AnimateTower.OnClientEvent
local barrel=node('Attachment'); barrel.WorldPosition=pos(6); handle.Barrel=barrel
local oldMuzzle=node('Attachment'); oldMuzzle.WorldPosition=pos(7); handle.Muzzle=oldMuzzle
event:Fire(tower,'Attack',target); assert(pool.Emissions==1 and pool.LastFrom==barrel.WorldPosition,'Barrel attachment must be the origin')
tower.Config.DamageType.Value='Fire'; event:Fire(tower,'Attack',target); assert(pool.Emissions==1)
tower.Config.DamageType.Value='Bullet'; local replacement=node('Model'); local newHandle=node('BasePart'); newHandle.Tower=tower; newHandle.Position=pos(10); replacement.Handle=newHandle; tower.Weapon=replacement
event:Fire(tower,'Attack',target); assert(pool.Emissions==2 and pool.LastFrom==newHandle.Position,'upgrade must replace cached muzzle')
newHandle.Position=pos(500); event:Fire(tower,'Attack',target); assert(pool.Emissions==2)
newHandle.Position=pos(5); info.GameSpeed.Value=0; event:Fire(tower,'Attack',target); assert(pool.Emissions==2)
info.GameSpeed.Value=1; render:Fire(0.01); assert(pool.Low)
info.GameRunning.Value=false; info.GameRunning.Changed:Fire(); assert(pool.ClearCount==1)
event:Fire(tower,'Attack',target); assert(pool.Emissions==2)

-- A dual-handle upgrade within the existing Weapon fires both current muzzle origins.
info.GameRunning.Value=true
local second=node('BasePart');second.Tower=tower;second.Position=pos(12);replacement.Handle2=second
local secondBarrel=node('Attachment');secondBarrel.WorldPosition=pos(13);second.Barrel=secondBarrel
local before=pool.Emissions
event:Fire(tower,'Attack',target)
assert(pool.Emissions==before+2 and pool.Origins[before+1]==newHandle.Position and pool.LastFrom==secondBarrel.WorldPosition,'dual Handle/Handle2 did not fire both barrels')
-- Explicit Handle1 is supported as the first-gun name, with no duplicate from a legacy Handle.
local first=node('BasePart');first.Tower=tower;first.Position=pos(15);replacement.Handle1=first
local firstBarrel=node('Attachment');firstBarrel.WorldPosition=pos(16);first.Barrel=firstBarrel
before=pool.Emissions;event:Fire(tower,'Attack',target)
assert(pool.Emissions==before+2 and pool.Origins[before+1]==firstBarrel.WorldPosition and pool.LastFrom==secondBarrel.WorldPosition,'Handle1/Handle2 was missed or first gun was duplicated')
replacement.Handle=nil
before=pool.Emissions;event:Fire(tower,'Attack',target);assert(pool.Emissions==before+2,'explicit numbered-only handles did not fire')
-- Four-handle primary weapons keep the same bounds and include every barrel.
for index=3,4 do local h=node('BasePart');h.Tower=tower;h.Position=pos(index*10);replacement['Handle'..index]=h end
before=pool.Emissions;event:Fire(tower,'Attack',target);assert(pool.Emissions==before+4)
-- Removing/replacing handles inside the cached weapon and replacing Barrel is detected immediately.
replacement.Handle3=nil;replacement.Handle4=nil;replacement.Handle1=nil
local third=node('BasePart');third.Tower=tower;third.Position=pos(19);replacement.Handle1=third
local changedBarrel=node('Attachment');changedBarrel.WorldPosition=pos(22);second.Barrel=changedBarrel
before=pool.Emissions;event:Fire(tower,'Attack',target)
assert(pool.Emissions==before+2 and pool.Origins[before+1]==third.Position and pool.LastFrom==changedBarrel.WorldPosition)
-- One distant barrel cannot cull the other, and each Barrel rather than its grip is culled.
third.Position=pos(500);before=pool.Emissions;event:Fire(tower,'Attack',target)
assert(pool.Emissions==before+1 and pool.LastFrom==changedBarrel.WorldPosition)
third.Position=pos(5);changedBarrel.WorldPosition=pos(500)
before=pool.Emissions;event:Fire(tower,'Attack',target);assert(pool.Emissions==before+1 and pool.LastFrom==third.Position)
changedBarrel.WorldPosition=pos(22)
-- Tight tokens/active-part budgets skip a whole volley instead of favoring the first barrel.
pool.Tokens=1;before=pool.Emissions;event:Fire(tower,'Attack',target);assert(pool.Emissions==before)
pool.Tokens=2;event:Fire(tower,'Attack',target);assert(pool.Emissions==before+2)
pool.Active=table.create(255,true);pool.Tokens=64;before=pool.Emissions
event:Fire(tower,'Attack',target);assert(pool.Emissions==before)
pool.Active={}
-- Invalid attachment types fall back to the part; lowercase weapon and a lone Handle2 are valid.
replacement.Handle1=nil;changedBarrel.Class='Folder';tower.Weapon=nil;tower.weapon=replacement
before=pool.Emissions;event:Fire(tower,'Attack',target);assert(pool.Emissions==before+1 and pool.LastFrom==second.Position)
local invalid=node('Model');replacement.Handle1=invalid
before=pool.Emissions;event:Fire(tower,'Attack',target);assert(pool.Emissions==before+1)
towers.ChildRemoved:Fire(tower)
destroyed:Fire(); assert(pool.Destroyed)

for _,c in event.Callbacks do assert(not c.Connected) end
print('Bullet client checks passed: single/dual/four barrels, Handle/Handle1 aliases, same-weapon upgrades and Barrel replacement, per-origin culling, whole-volley budgets, fallback/lowercase/missing handles, Bullet-only, pause, low VFX, match end and listener cleanup')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code); f.flush()
 subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
