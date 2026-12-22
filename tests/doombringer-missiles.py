"""Exercise the production curled missile path and batched visuals with geometry boundaries."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R'
files={
 'engine':root/'tests/fixtures/settings-engine.luau',
 'geometry':root/'tests/fixtures/projectile-engine.luau',
 'path':base/'ReplicatedStorage/GameModules/DoombringerMissilePath.luau',
 'visuals':base/'ReplicatedStorage/GameModules/DoombringerMissileVisuals.luau',
}
code='local sources={}\n'+''.join(f'sources.{key}=[====[{p.read_text()}]====]\n' for key,p in files.items())
code+=r'''
local engine=assert(loadstring(sources.engine))()
local geometry=assert(loadstring(sources.geometry))()(engine)
local Vector3,CFrame,node=geometry.Vector3,geometry.CFrame,geometry.Node
local v=Vector3.new
local wall=0
local env=setmetatable({os={clock=function() return wall end},Vector3=Vector3,CFrame=CFrame,Instance=geometry.Instance,Color3=geometry.Color3,
 ColorSequence=geometry.ColorSequence,NumberSequence=geometry.NumberSequence,Enum=geometry.Enum,typeof=geometry.typeof},{__index=getfenv()})
local fn=assert(loadstring(sources.path));setfenv(fn,env);local Path=fn()
local function close(a,b) return (a-b).Magnitude<1e-6 end
for index=1,24 do
 local data={From=v(0,4,0),To=v(index%2==0 and 0 or index*15,index%3*2,index%4*12),Height=55+index,
  Side=v(index%5-2,0,index%7-3),Phase=index*.7,Turns=1.2+index%3*.3,Curl=8}
 local path=Path.new(data)
 local first,up=path:Sample(0);local last,down=path:Sample(1)
 assert(close(first,data.From) and close(last,data.To),'path misses launch or target endpoint')
 assert(up.Y>.98 and down.Y<-.95,'rocket must launch skyward and dive smoothly')
 local previous,direction=path:Sample(0)
 local shortest,longest=math.huge,0
 for sample=1,240 do
  local position,tangent=path:Sample(sample/240)
  assert(position.X==position.X and tangent.X==tangent.X and math.abs(tangent.Magnitude-1)<1e-6,'nonfinite tangent')
  assert(tangent:Dot(direction)>.65,'path made a sharp turn')
  local length=(position-previous).Magnitude;shortest=math.min(shortest,length);longest=math.max(longest,length)
  previous,direction=position,tangent
 end
 assert(longest/shortest<1.5,'arc-distance sampling made rocket speed jump')
 for _,t in {.01,.2,.5,.8,.99} do
  local derivative=(path:Point(t+.00001)-path:Point(t-.00001)).Unit
  assert(derivative:Dot(path:Tangent(t).Unit)>.99999,'orientation is not the actual path tangent')
 end
end
-- Actual renderer handles Parts and Models, local muzzle position, offsets and cleanup.
env.script={Parent={DoombringerMissilePath=Path}};env.require=function(module) return module end
fn=assert(loadstring(sources.visuals));setfenv(fn,env);local Visuals=fn()
local world=node('Workspace','Workspace');local parent=node('Folder','Visual',world)
local rep=node('Folder','Rep');local particles=node('Folder','Particles',rep)
local rocket=node('Part','Rocket',particles);rocket.CFrame=CFrame.new();rocket.Size=v(.4,.4,2)
node('Script','Unwanted',rocket)
local explosion=node('Model','DemoExplosion',particles)
local inner=node('Part','Inner',explosion);inner.CFrame=CFrame.new(v(100,4,20));inner.Size=v(1,1,1)
local outer=node('Part','Outer',explosion);outer.CFrame=inner.CFrame;outer.Size=v(1,1,1);explosion.PrimaryPart=inner
local sound=node('Sound','Explosion',inner);sound.TimeLength=2;sound.PlaybackSpeed=1;sound.Looped=true;sound.TimePosition=.5
local attachment=node('Attachment','Attachment',inner)
for _,name in {'Fire','Smoke','Embers','Streaks'} do
 local emitter=node('ParticleEmitter',name,attachment);emitter.Lifetime={Min=.5,Max=1};emitter.TimeScale=1;emitter.Enabled=true
end
node('Script','Unwanted',explosion)
local enemy=node('Model','Doombringer',world);local missiles=node('Model','Missiles',enemy);local cannon=node('Part','Cannon',missiles)
local start=node('Attachment','Start',cannon);start.WorldCFrame=CFrame.new(v(2,6,3))
local batches=0
function world:BulkMoveTo(parts,frames)
 batches+=1
 for i,part in parts do assert(part.Parent);part.CFrame=frames[i];part.Position=frames[i].Position end
end
local controller=Visuals.new(world,parent,rep)
local originalStep=controller.Step
controller.Step=function(self,dt) wall+=dt;originalStep(self,dt) end
for i=1,8 do
 assert(controller:Launch(enemy,{Id=i,From=v(0,0,0),To=v(i*8,0,0),Duration=3.5,Height=60,Side=v(i,0,-i),Phase=i,Turns=1.5,Curl=8}))
end
assert(#controller.Flights==8 and #parent:GetChildren()==8)
for _,flight in controller.Flights do
 assert(close(flight.Object.Position,start.WorldCFrame.Position),'rocket did not start at the visible cannon')
 assert(not flight.Object:FindFirstChild('Unwanted') and flight.Object.Anchored and not flight.Object.CanCollide and not flight.Object.CanQuery and not flight.Object.CanTouch)
 assert(flight.Object:FindFirstChildWhichIsA('Trail',true),'missing visible trail')
end
local previousRight={}
for frame=1,209 do
 controller:Step(1/60)
 assert(batches==frame,'missiles did not share one movement batch per frame')
 for i,flight in controller.Flights do
  local point,direction=flight.Path:Sample(math.min(1,flight.Time/flight.Duration))
  assert(close(flight.Object.Position,point),'projectile moved off its path')
  assert(flight.Object.CFrame.LookVector:Dot(direction)>.99999,'rocket nose is not facing along its path')
  if previousRight[i] then assert(flight.Object.CFrame.RightVector:Dot(previousRight[i])>.5,'rocket flipped at the top of its arc') end
  previousRight[i]=flight.Object.CFrame.RightVector
 end
end
local before=controller.Flights[1].Object.Position
controller:Step(0);assert(close(controller.Flights[1].Object.Position,before),'pause moved missiles')
controller:Impact(enemy,1,v(8,0,0),5)
assert(#controller.Flights==7 and #controller.Retired==1 and #controller.Bursts==1)
local burst=controller.Bursts[1]
assert(burst.Object.Name=='DemoExplosion' and close(burst.Inner.CFrame.Position,v(8,0,0)) and close(burst.Outer.CFrame.Position,v(8,0,0)))
assert(not burst.Object:FindFirstChild('Unwanted') and burst.Inner.Anchored and not burst.Inner.CanCollide and not burst.Inner.CanQuery and not burst.Inner.CanTouch)
assert(burst.Inner.Explosion.PlayCalls==1 and not burst.Inner.Explosion.Looped and burst.Inner.Explosion.TimePosition==0)
for _,effect in burst.Inner.Attachment:GetChildren() do assert(effect.Emitted==15 and not effect.Enabled,'impact must emit one burst of 15 per emitter') end
assert(sound.PlayCalls==nil and sound.Looped and attachment.Fire.Enabled,'template was mutated')
controller:Step(.2);assert(burst.Inner.Size.X>1 and burst.Outer.Size.X>burst.Inner.Size.X)
controller:Step(.51);assert(#controller.Bursts==1 and burst.Hidden and burst.Inner.Transparency==1,'particle/sound tail was cut off with the pulse')
controller:Step(3.7);assert(#controller.Bursts==0)
-- A longer sound or particle lifetime must outlive the default pulse cleanup.
sound.TimeLength=7;attachment.Smoke.Lifetime={Min=1,Max=8}
controller:Impact(enemy,99,v(2,0,0),5);local long=controller.Bursts[1]
controller:Step(4.4);assert(long.Object.Parent==parent)
controller:Step(3.9);assert(#controller.Bursts==0)
-- Missing optional sound/particles and delayed sound loading cannot stall cleanup.
sound:Destroy();attachment:Destroy()
controller:Impact(enemy,100,v(3,0,0),5)
assert(#controller.Bursts==1);controller:Step(4.4);assert(#controller.Bursts==0)
local delayed=node('Sound','Explosion',inner);delayed.TimeLength=0;delayed.PlaybackSpeed=1
controller:Impact(enemy,101,v(4,0,0),5);local loading=controller.Bursts[1]
controller:Step(3);loading.Sound.TimeLength=6;controller:Step(.01)
controller:Step(3);assert(loading.Object.Parent==parent,'late-loaded sound was truncated')
controller:Step(3.3);assert(#controller.Bursts==0)
-- Missing DemoExplosion removes the spent missile without making a generic bubble.
explosion.Parent=nil;controller:Impact(enemy,102,v(5,0,0),5);assert(#controller.Bursts==0)
explosion.Parent=particles
controller:Clear(enemy);assert(not controller:HasWork() and #parent:GetChildren()==0)
-- Model offsets and authored front-axis correction remain intact.
rocket:Destroy()
local model=node('Model','Rocket',particles);local body=node('Part','Body',model);local fin=node('Part','Fin',model)
body.CFrame=CFrame.new();fin.CFrame=CFrame.new(v(1,0,0));model.PrimaryPart=body
model:SetAttribute('FrontOffset',CFrame.Angles(0,math.pi,0))
assert(controller:Launch(enemy,{Id=9,From=v(0,0,0),To=v(20,0,0),Duration=3,Height=65,Side=v(3,0,5)}))
controller:Step(.1)
local flight=controller.Flights[1];local p,d=flight.Path:Sample(flight.Time/flight.Duration)
local actual=flight.Object.PrimaryPart.CFrame
assert((-actual.LookVector):Dot(d)>.99999,'authored +Z-facing rocket correction was lost')
assert(math.abs((flight.Object.Fin.Position-flight.Object.Body.Position).Magnitude-1)<1e-6,'model parts separated during flight')
enemy.Parent=nil;controller:Step(.01);assert(not controller:HasWork() and #parent:GetChildren()==0)
-- Missing assets and visual budgets cannot create unbounded work.
model.Parent=nil;assert(not controller:Launch(enemy,{Id=10}))
model.Parent=particles;enemy.Parent=world;controller.Maximum=2
for i=1,2 do assert(controller:Launch(enemy,{Id=i,From=v(0,0,0),To=v(2,0,0),Duration=1})) end
assert(not controller:Launch(enemy,{Id=3}));controller:Clear();assert(not controller:HasWork())
print('Doombringer missiles passed: endpoint/tangent continuity, curled ascent/dive, even travel, all-frame facing/roll stability, Parts/Models/front offsets, visible launch/trails, batching, pause, DemoExplosion placement, 15-particle bursts, Inner.Explosion sound, full tails/late loading, missing assets and bounded cleanup')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
