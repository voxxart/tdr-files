"""Actual ice-shell lifecycle and cached Walk freeze/virtualization without restarting its pose."""
from pathlib import Path
import subprocess
import tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R'
paths={
 'engine':root/'tests/fixtures/settings-engine.luau',
 'geometry':root/'tests/fixtures/projectile-engine.luau',
 'ice':base/'ReplicatedStorage/GameModules/EnemyFreezeVisuals.luau',
 'budget':base/'ReplicatedStorage/GameModules/EnemyAnimationBudget.luau',
 'visibility':base/'ReplicatedStorage/GameModules/ScreenVisibility.luau',
}
animations=(base/'StarterPlayer/StarterPlayerScripts/Animations.client.luau').read_text()
a=animations.index('local function frostWalkFactor(')
track_speed=animations[a:animations.index('\nlocal function disconnectConnection(',a)]
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local engine=assert(loadstring(sources.engine))();local geo=assert(loadstring(sources.geometry))()(engine)
local V,C=geo.Vector3,geo.CFrame
local function decorate(n)
 rawset(n,'FindFirstChildOfClass',n.FindFirstChildWhichIsA)
 rawset(n,'GetFullName',function(self) return self.Name end)
 local clone=n.Clone
 rawset(n,'Clone',function(self) return decorate(clone(self)) end)
 return n
end
local function node(...) return decorate(geo.Node(...)) end
local world=node('Workspace');local visual=node('Folder','Visual',world)
local env=setmetatable({workspace=world,Instance={new=function(class) return node(class) end},Vector3=V,CFrame=C,Enum={Material={Ice=1}},Color3=geo.Color3},{__index=getfenv()})
local chunk=assert(loadstring(sources.ice));setfenv(chunk,env);local Ice=chunk()
local function model()
 local m=node('Model','Enemy',world);local root=node('Part','HumanoidRootPart',m)
 root.CFrame=C.new(2,3,4);m.PrimaryPart=root;m:SetAttribute('Frozen',true)
 local parts={}
 for i,name in {'Head','UpperTorso','LeftArm','RightArm','LeftLeg','RightLeg'} do
  local p=node(if i==1 then 'MeshPart' else 'Part',name,m)
  p.CFrame=C.new(i,3,4);p.Size=V.new(1,2,1);parts[i]=p
 end
 local mesh=node('SpecialMesh','BodyGeometry',parts[2]);mesh.Scale=V.new(1,1,1)
 local hidden=node('Part','Hidden',m);hidden.Transparency=1
 node('Script','DoNotCopy',parts[1]);node('ParticleEmitter','DoNotCopy',parts[1])
 return m,{Model=m,Root=root},parts
end
local function update(state,dt)
 Ice.BeginFrame(dt or 1/30);Ice.Update(state,state.Root.CFrame,V.zero,dt or 1/30)
end
local m,state,body=model();update(state)
local group=assert(state.FreezeIce)
assert(#group.Parts==8 and #visual:GetChildren()==8,'six fitted shells and two small crystals expected')
local first=group.Parts[1];local shell=first.Object
assert(shell.Parent==visual and shell.Material==1 and shell.Transparency<1)
assert(shell.Props.CanCollide==false and shell.Props.CanQuery==false and shell.Props.CanTouch==false and shell.Props.Anchored==false and shell.Massless)
assert(shell:GetChildren()[1]:IsA('WeldConstraint') and shell:GetChildren()[1].Part0==first.Source,'ice must follow the animated source limb')
assert(not shell:FindFirstChild('DoNotCopy') and shell.TextureID=='','geometry clones copied behavior/texture')
assert(shell.Size.X>first.Size.X and shell.Size.X<first.Size.X+.13)
for _=1,20 do update(state) end
local oldTransparency=shell.Transparency;local oldSize=shell.Size.X
local meshShell
for _,entry in group.Parts do if entry.Mesh then meshShell=entry end end
assert(meshShell and meshShell.Mesh.Scale.X>1,'SpecialMesh ice must expand its actual geometry to avoid surface overlap')
m:SetAttribute('Frozen',false);m:SetAttribute('FreezeCoated',true);m:SetAttribute('FreezeRatio',.5)
update(state)
assert(state.FreezeIce==group and shell.Transparency>oldTransparency and shell.Size.X<oldSize,'partial thaw must smoothly thin and fade existing limb ice')
assert(shell.Transparency<1-.62*.5^.7,'melt must ease toward the new ratio instead of snapping')
for _=1,30 do update(state) end
assert(math.abs(shell.Transparency-(1-.62*.5^.7))<.002)
m:SetAttribute('FreezeCoated',false)
for _=1,30 do update(state) end
assert(not state.FreezeIce and shell.Parent==nil and #visual:GetChildren()==0)
m:SetAttribute('Frozen',true);Ice.BeginFrame(.1);Ice.Update(state,C.new(500,0,0),V.zero,.1);assert(not state.FreezeIce)
m:SetAttribute('LightweightEnemy',true);update(state);assert(not state.FreezeIce)
m:SetAttribute('EnemyVisualReady',true);update(state);assert(state.FreezeIce)
-- Body streaming/replacement and repeated cleanup release the entire group.
body[1].Parent=nil;update(state);assert(not state.FreezeIce)
Ice.Clear(state);Ice.Clear(state)
local records={}
for i=1,40 do local _,r=model();table.insert(records,r) end
Ice.BeginFrame(.1)
for _,r in records do Ice.Update(r,r.Root.CFrame,V.zero,.1) end
local built=0;for _,r in records do if r.FreezeIce then built+=1 end end
assert(built==Ice.Settings.BuildsPerFrame,'large freeze bursts exceeded the per-frame rig build budget')
for _=1,25 do
 Ice.BeginFrame(.1);for _,r in records do Ice.Update(r,r.Root.CFrame,V.zero,.1) end
end
built=0;for _,r in records do if r.FreezeIce then built+=1 end end
assert(built==Ice.Settings.MaxActive and #visual:GetChildren()<=Ice.Settings.MaxParts)
for _,r in records do Ice.Clear(r) end
assert(#visual:GetChildren()==0,'thaw/death/renderer cleanup leaked ice parts')
-- The global part cap also holds when a rig contains more than eighteen visible parts.
local _,large=model()
for i=1,40 do node('Part','Limb'..i,large.Model) end
update(large)
assert(#large.FreezeIce.Parts==24,'per-enemy body-part cap was not enforced')
Ice.Clear(large)
local complex={}
for i=1,30 do
 local _,r=model();for k=1,40 do node('Part','Limb'..k,r.Model) end;table.insert(complex,r)
end
for _=1,25 do
 Ice.BeginFrame(.1);for _,r in complex do Ice.Update(r,r.Root.CFrame,V.zero,.1) end
end
assert(#visual:GetChildren()==504 and #visual:GetChildren()<=Ice.Settings.MaxParts,'complex rigs exceeded the global ice-part cap')
for _,r in complex do Ice.Clear(r) end
assert(#visual:GetChildren()==0)
-- Execute the real animation speed function and budget state machine.
local Visibility=assert(loadstring(sources.visibility))()
local fn=assert(loadstring(sources.budget));setfenv(fn,setmetatable({script={Parent={ScreenVisibility='visibility'}},require=function() return Visibility end},{__index=getfenv()}));local Budget=fn()
local gameSpeed=1
local FrozenUnitAttackTracks,SpeedOverrides,ActiveReaperTowerCasts={},{},{}
local enemyAnimationBudget
''' + track_speed + r'''
local camera={ViewportSize={X=1920,Y=1080},FieldOfView=70,CFrame={PointToObjectSpace=function(_,p) return p end}}
local walk={Name='Walk',Length=2,Looped=true,TimePosition=.7,IsPlaying=true,Speed=1,PlayCalls=0,StopCalls=0}
function walk:AdjustSpeed(v) self.Speed=v end
function walk:Play() self.IsPlaying=true;self.PlayCalls+=1 end
function walk:Stop() self.IsPlaying=false;self.StopCalls+=1 end
local enemy={Name='Enemy',Parent=true,PrimaryPart={Parent=true,Position={X=0,Y=0,Z=-100}},Attributes={},Tracks={Walk=walk}}
function enemy:GetAttribute(k) return self.Attributes[k] end
function enemy:FindFirstChild() return self.PrimaryPart end
function enemy:GetExtentsSize() return {Magnitude=4} end
local adapter={IsEnemy=function() return true end,Camera=function() return camera end,Tracks=function(m) return m.Tracks end,
 Frozen=function(m) return m:GetAttribute('Frozen')==true end,WalkFactor=frostWalkFactor,Rate=function() return 1 end,
 Speed=updateTrackSpeed,Play=function() error('freeze must not restart Walk') end,Fallback=function() error('freeze lost the current pose') end}
enemyAnimationBudget=Budget.new(adapter)
enemyAnimationBudget:Observe(enemy)
enemy.Attributes.Frozen=true;enemyAnimationBudget:Step(.1,1)
assert(walk.Speed==0 and walk.TimePosition==.7 and walk.IsPlaying and walk.PlayCalls==0 and walk.StopCalls==0)
gameSpeed=2;updateTrackSpeed(enemy,walk,'Walk');assert(walk.Speed==0,'timescale must not resume a frozen track')
enemyAnimationBudget:Step(10,2);assert(walk.TimePosition==.7)
-- Visibility virtualization must exclude all frozen time, then recover the original pose.
enemy.PrimaryPart.Position.X=1000;enemyAnimationBudget:Step(.1,2);assert(not walk.IsPlaying)
enemyAnimationBudget:Step(10,2);enemy.PrimaryPart.Position.X=0;enemyAnimationBudget:Step(.1,2)
assert(walk.IsPlaying and walk.Speed==0 and math.abs(walk.TimePosition-.7)<1e-7)
enemyAnimationBudget:Pause(enemy,true)
enemy.Attributes.Frozen=false;enemyAnimationBudget:Step(.1,2);assert(walk.Speed==0,'thaw must not release a separate animation pause')
enemyAnimationBudget:Pause(enemy,false);updateTrackSpeed(enemy,walk,'Walk');assert(walk.Speed==2 and walk.TimePosition==.7)
-- Walk/Walk2 follow frost without changing attack rate or restarting a track.
local walk2=table.clone(walk);walk2.Name='Walk2';walk2.TimePosition=.5
local attack=table.clone(walk);attack.Name='Attack';attack.TimePosition=0;attack.Looped=false;attack.Length=10;attack.Speed=2
enemy.Tracks.Walk2=walk2;enemy.Tracks.Attack=attack
enemy.Attributes.FreezeRatio=.9;enemyAnimationBudget:Step(0,2)
assert(math.abs(walk.Speed-.2)<1e-8 and math.abs(walk2.Speed-.2)<1e-8 and attack.Speed==2)
assert(walk.TimePosition==.7,'frost rate updates restarted the walk')
enemy.PrimaryPart.Position.X=1000;enemyAnimationBudget:Step(0,2)
enemyAnimationBudget:Step(1,2)
enemy.Attributes.FreezeRatio=.5;enemyAnimationBudget:Step(0,2)
enemyAnimationBudget:Step(1,2)
enemy.PrimaryPart.Position.X=0;enemyAnimationBudget:Step(0,2)
assert(math.abs(walk.TimePosition-1.9)<1e-7 and math.abs(walk2.TimePosition-1.7)<1e-7,'hidden walk phase ignored changing frost rates')
assert(math.abs(attack.TimePosition-4)<1e-7 and walk.Speed==1 and attack.Speed==2,'partial frost slowed an attack animation')
enemy.Attributes.Frozen=true;enemyAnimationBudget:Step(0,2)
enemy.PrimaryPart.Position.X=1000;enemyAnimationBudget:Step(0,2)
enemyAnimationBudget:Step(50,2)
enemy.Attributes.Frozen=false;enemy.Attributes.FreezeRatio=.75;enemyAnimationBudget:Step(0,2)
enemyAnimationBudget:Step(1,2)
enemy.PrimaryPart.Position.X=0;enemyAnimationBudget:Step(0,2)
assert(math.abs(walk.TimePosition-.4)<1e-7 and math.abs(attack.TimePosition-6)<1e-7,'full-freeze pause or timescale was counted twice')
SpeedOverrides.Enemy=3;updateTrackSpeed(enemy,walk,'Walk');assert(walk.Speed==1.5,'authored walk speed override was lost')
SpeedOverrides.Enemy=nil
enemy.Attributes.FreezeRatio=.999998;enemyAnimationBudget:Step(0,2)
assert(walk.Speed>0 and math.abs(walk.Speed-.000004)<1e-9,'partial boss frost incorrectly stopped Walk')
enemy.Attributes.FreezeRatio=0;enemyAnimationBudget:Step(0,2);assert(walk.Speed==2)
gameSpeed=0;updateTrackSpeed(enemy,walk,'Walk');assert(walk.Speed==0)
gameSpeed=2
enemy.Attributes.FreezeRatio=0/0;updateTrackSpeed(enemy,walk,'Walk');assert(walk.Speed==2)
enemy.Parent=nil;enemyAnimationBudget:Step(.1,2);assert(#enemyAnimationBudget.Records==0)
print('Freeze presentation passed: bounded local ice shells, rig/streaming offsets, distance/model/part/build caps, complete cleanup, actual Walk speed/pose, timescale and offscreen/manual-pause virtualization')
'''
with tempfile.TemporaryDirectory() as directory:
 p=Path(directory)/'freeze-presentation.luau';p.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(p)],check=True,cwd=root)
