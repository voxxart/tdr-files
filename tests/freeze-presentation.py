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
a=animations.index('local function updateTrackSpeed(')
track_speed=animations[a:animations.index('\nlocal function disconnectConnection(',a)]
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local engine=assert(loadstring(sources.engine))();local geo=assert(loadstring(sources.geometry))()(engine)
local node,V,C=geo.Node,geo.Vector3,geo.CFrame
local world=node('Workspace');local visual=node('Folder','Visual',world)
local env=setmetatable({workspace=world,Instance=geo.Instance,Vector3=V,Enum={Material={Ice=1}},Color3=geo.Color3},{__index=getfenv()})
local chunk=assert(loadstring(sources.ice));setfenv(chunk,env);local Ice=chunk()
local function model()
 local m=node('Model','Enemy',world);local root=node('Part','HumanoidRootPart',m)
 root.CFrame=C.new(2,3,4);m.PrimaryPart=root;m:SetAttribute('Frozen',true)
 rawset(m,'GetBoundingBox',function() return C.new(2,4,4),V.new(3,6,3) end)
 return m,{Model=m,Root=root}
end
local m,state=model();Ice.Update(state,C.new(10,0,0),V.zero)
local shell=state.FreezeShell
assert(shell and shell.Parent==visual and shell.Material==1 and shell.Transparency==.65)
assert(shell.Props.CanCollide==false and shell.Props.CanQuery==false and shell.Props.CanTouch==false)
assert(shell.CFrame.Position.X==10 and shell.CFrame.Position.Y==1,'ice must preserve the rig bounding-box offset')
Ice.Update(state,C.new(11,0,0),V.zero);assert(state.FreezeShell==shell and shell.CFrame.Position.X==11,'reuse the existing shell while frozen')
m:SetAttribute('Frozen',false);Ice.Update(state,C.new(),V.zero)
assert(not state.FreezeShell and shell.Parent==nil)
m:SetAttribute('Frozen',true);Ice.Update(state,C.new(500,0,0),V.zero);assert(not state.FreezeShell,'distance must bound effects')
m:SetAttribute('LightweightEnemy',true);Ice.Update(state,C.new(),V.zero);assert(not state.FreezeShell,'streaming proxies must wait for their visual rig')
m:SetAttribute('EnemyVisualReady',true);Ice.Update(state,C.new(),V.zero);assert(state.FreezeShell)
Ice.Clear(state);Ice.Clear(state)
local records={}
for i=1,70 do local _,r=model();table.insert(records,r);Ice.Update(r,C.new(),V.zero) end
assert(#visual:GetChildren()==Ice.Settings.MaxActive and Ice.Settings.MaxActive==64)
for _,r in records do Ice.Clear(r) end
assert(#visual:GetChildren()==0,'thaw/death/renderer cleanup leaked an ice part')
local _,r=model();Ice.Update(r,C.new(),V.zero);assert(r.FreezeShell,'cleanup must release the global shell budget');Ice.Clear(r)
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
 Frozen=function(m) return m:GetAttribute('Frozen')==true end,Rate=function() return 1 end,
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
enemy.Parent=nil;enemyAnimationBudget:Step(.1,2);assert(#enemyAnimationBudget.Records==0)
print('Freeze presentation passed: bounded local ice shells, rig/streaming offsets, distance/64 cap, complete cleanup, actual Walk speed/pose, timescale and offscreen/manual-pause virtualization')
'''
with tempfile.TemporaryDirectory() as directory:
 p=Path(directory)/'freeze-presentation.luau';p.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(p)],check=True,cwd=root)
