"""Execute Swordmaster FX, shared explosion visuals, motion and animation locks."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R'
paths={
 'fixture':root/'tests/fixtures/settings-engine.luau',
 'geometry':root/'tests/fixtures/projectile-engine.luau',
 'settings':base/'ReplicatedStorage/GameModules/SwordmasterSettings.luau',
 'motion':base/'ReplicatedStorage/GameModules/SwordmasterMotion.luau',
 'explosions':base/'ReplicatedStorage/GameModules/DoombringerMissileVisuals.luau',
 'path':base/'ReplicatedStorage/GameModules/DoombringerMissilePath.luau',
 'client':base/'StarterPlayer/StarterPlayerScripts/Hardmode/Swordmaster.client.luau',
}
animations=(base/'StarterPlayer/StarterPlayerScripts/Animations.client.luau').read_text()
a=animations.index('local DoombringerAnimationLocks =');locks=animations[a:animations.index('local PreloadingAnimationIds =',a)]
a=animations.index("-- Swordmaster's optional casts preserve Walk");handler=animations[a:animations.index('-- Stop only cached local tracks.',a)]
a=animations.index('local function stopAllModelAnimationTracks(');stopper=animations[a:animations.index('local function handleReaperAbilityAnimation(',a)]
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local fixture=assert(loadstring(sources.fixture))();local geo=assert(loadstring(sources.geometry))()(fixture)
local V,CF=geo.Vector3,geo.CFrame
local previous=getmetatable(V.zero).__index
getmetatable(V.zero).__index=function(v,k)
 if k=='Lerp' then return function(a,b,t) return a+(b-a)*t end end
 return previous(v,k)
end
local function node(class,name,parent)
 local n=geo.Node(class,name,parent)
 rawset(n,'FindFirstChildOfClass',n.FindFirstChildWhichIsA)
 if class=='Sound' then
  n.PlaybackSpeed=1.25;n.TimeLength=.25
  rawset(n,'Pause',function(self) self.IsPlaying=false;self.Paused=true end)
  rawset(n,'Resume',function(self) self.IsPlaying=true;self.Paused=false end)
 elseif class=='ParticleEmitter' then n.Lifetime={Max=1};n.TimeScale=1;n.Enabled=false
 elseif class=='Beam' then n.Enabled=false end
 return n
end
local beat=fixture.Signal();local wall=0
local world=node('Workspace','Workspace');local mobs=node('Folder','Mobs',world);local visual=node('Folder','Visual',world)
local info=node('Folder','Info',world)
local speed=node('NumberValue','GameSpeed',info);speed.Value=1
local running=node('BoolValue','GameRunning',info);running.Value=true
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep)
local settingModule=node('ModuleScript','SwordmasterSettings',gm);local explosionModule=node('ModuleScript','DoombringerMissileVisuals',gm)
local events=node('Folder','Events',rep);local remote=node('RemoteEvent','Ability',node('Folder','SwordMaster',events));remote.OnClientEvent=fixture.Signal()
local particles=node('Folder','Particles',rep)
local template=node('Model','SwordMasterSword',particles);local blade=node('Part','Blade',template);template.PrimaryPart=blade
node('ParticleEmitter','Sparks',blade)
local explosion=node('Model','DemoExplosion',particles);local inner=node('Part','Inner',explosion);explosion.PrimaryPart=inner
node('ParticleEmitter','Sparks',inner);node('Sound','Explosion',inner)
local clientScript=node('LocalScript','SwordmasterFX')
local env=setmetatable({game={GetService=function(_,name) return if name=='ReplicatedStorage' then rep elseif name=='RunService' then {Heartbeat=beat} else error(name) end},
 workspace=world,script=clientScript,Vector3=V,CFrame=CF,Instance={new=function(class) return node(class) end},typeof=geo.typeof,
 os={clock=function() return wall end},Enum=geo.Enum,ColorSequence=geo.ColorSequence,Color3=geo.Color3,NumberSequence=geo.NumberSequence},{__index=getfenv()})
local modules={}
local function load(key)
 if key==settingModule then key='settings' elseif key==explosionModule then key='explosions' end
 if modules[key] then return modules[key] end
 local fn=assert(loadstring(sources[key],key))
 local localEnv=setmetatable({script={Parent={SwordmasterSettings='settings',DoombringerMissilePath='path'}}},{__index=env})
 setfenv(fn,localEnv);modules[key]=fn();return modules[key]
end
env.require=load
local settings=load('settings');local motion=load('motion')
local fn=assert(loadstring(sources.client,'client'));setfenv(fn,env);fn()
local function connections(s)
 local count=0;for _,entry in s.Entries do if entry.Connected then count+=1 end end;return count
end
local function step(dt) wall+=dt;beat:Fire(dt) end
local function boss()
 local b=node('Model','Swordmaster',mobs);local stats=node('Folder','EnemyStats',b);node('NumberValue','Health',stats).Value=250000
 local root=node('Part','HumanoidRootPart',b);b.PrimaryPart=root
 for _,name in {'Fire','Scream','Rage'} do node('Sound',name,root) end
 local sword=node('Model','Sword',b);local handle=node('Part','Handle',sword);handle.Transparency=.25;sword.PrimaryPart=handle;node('Part','Blade',sword)
 local back=node('Model','BackSword',b);node('Part','Blade',back).Transparency=1
 local torso=node('Part','Torso',b);local emp=node('Attachment','EMPATTACH',torso)
 node('ParticleEmitter','EMP1',emp);node('ParticleEmitter','EMP2',emp);node('ParticleEmitter','Regeneration',torso)
 local head=node('Part','Head',b);local fire=node('Folder','Fire',node('Model','Dominus',head));node('ParticleEmitter','Fire',node('Attachment','Flame',fire))
 local weapon=node('Model','Weapon',b);local gun=node('Part','Handle',weapon);local start=node('Attachment','Start',gun)
 start.WorldPosition=V.new(0,5,0);start.WorldCFrame=CF.new(start.WorldPosition)
 node('Beam','Laser',gun)
 return b
end
local id=0
local function start(b,name)
 id+=1;remote.OnClientEvent:Fire('Start',b,name,nil,id)
 assert(connections(beat)==1,'more than one active FX heartbeat')
 return id
end
local function event(action,b,name,data,castId) remote.OnClientEvent:Fire(action,b,name,data,castId or id) end
local function swords()
 local out={};for _,o in visual:GetChildren() do if o.Name=='SwordMasterSword' then table.insert(out,o) end end;return out
end
local function tipFacing(object,direction)
 local primary=object:IsA('BasePart') and object or (object.PrimaryPart or object:FindFirstChildWhichIsA('BasePart',true))
 assert((-primary.CFrame.UpVector):Dot(direction.Unit)>1-1e-8,'sword tip did not follow its travel direction')
end
local b=boss();assert(connections(beat)==0)
start(b,'SwordThrow');step(.549);assert(b.Sword.Handle.Transparency==.25)
step(.0011);assert(b.Sword.Handle.Transparency==1 and b.Sword.Blade.Transparency==1)
event('SwordLaunch',b,'SwordThrow',{Id=1,To=V.new(10,0,0),Duration=.15,ReturnAt=.35})
step(.149);assert(#swords()==1);tipFacing(swords()[1],V.xAxis)
event('SwordImpact',b,'SwordThrow',{Id=1,Position=V.new(10,0,0),Radius=3})
step(.101);assert(#swords()==1);tipFacing(swords()[1],-V.xAxis)
step(.100);assert(#swords()==0 and b.Sword.Handle.Transparency==.25 and b.Sword.Blade.Transparency==0)
event('End',b,'SwordThrow');step(.01);assert(connections(beat)==0)
-- A vertical fall remains finite and uses the authored multi-part sword model.
start(b,'SwordRain')
event('SwordLaunch',b,'SwordRain',{Id=1,From=V.new(10,100,0),To=V.new(10,0,0),Duration=.6})
step(.3);assert(#swords()==1 and math.abs(swords()[1]:GetPivot().Position.Y-50)<1e-6);tipFacing(swords()[1],-V.yAxis)
step(.3);event('SwordImpact',b,'SwordRain',{Id=1,Position=V.new(10,0,0),Radius=2})
local burst=visual:FindFirstChild('DemoExplosion')
assert(burst and burst.Inner.Sparks.Emitted==15 and burst.Inner.Explosion.PlayCalls==1)
event('End',b,'SwordRain');assert(#swords()==0 and burst.Parent==visual,'ending rain cut off its explosion')
step(5);assert(not burst.Parent and connections(beat)==0)
-- Oblique flight and recall keep the tip, not the hilt, pointed along velocity.
start(b,'SwordThrow');local diagonal=V.new(10,5,7)
event('SwordLaunch',b,'SwordThrow',{Id=1,To=diagonal,Duration=.15,ReturnAt=.35})
tipFacing(swords()[1],diagonal);step(.06);tipFacing(swords()[1],diagonal)
speed.Value=0;step(1);tipFacing(swords()[1],diagonal)
speed.Value=1;step(.15);tipFacing(swords()[1],-diagonal)
event('End',b,'SwordThrow');step(.01)
-- A rotated/translated model pivot cannot change the blade axis or steer its path.
local authored=blade.CFrame;template.PrimaryPart=nil
blade.CFrame=CF.new(V.new(3,4,5))*CF.Angles(.4,.2,.8);blade.Position=blade.CFrame.Position
template.Pivot=CF.new(V.new(-2,7,5))*CF.Angles(.2,.3,.4)
template:SetAttribute('FrontOffset',CF.Angles(-math.pi/2,0,0)) -- Legacy orientation must not flip the blade.
start(b,'SwordRain');local from=V.new(10,100,0);local destination=V.new(10,0,0)
event('SwordLaunch',b,'SwordRain',{Id=1,From=from,To=destination,Duration=.6})
local moved=swords()[1];tipFacing(moved,-V.yAxis)
assert((moved.Blade.Position-from).Magnitude<1e-7,'pivot compensation moved the blade off the launch point')
step(.3);tipFacing(moved,-V.yAxis)
assert((moved.Blade.Position-V.new(10,50,0)).Magnitude<1e-7,'model pivot offset steered the flight away from the target')
event('End',b,'SwordRain');step(.01)
template.PrimaryPart=blade;blade.CFrame=authored;blade.Position=authored.Position
-- Standalone BasePart templates follow the same tip-first rule.
template.Parent=nil;local partTemplate=node('Part','SwordMasterSword',particles)
start(b,'SwordThrow');event('SwordLaunch',b,'SwordThrow',{Id=1,To=V.new(-5,2,3),Duration=.15,ReturnAt=.35})
tipFacing(swords()[1],V.new(-5,2,3));step(.2);tipFacing(swords()[1],V.new(5,-2,-3))
event('End',b,'SwordThrow');step(.01);partTemplate:Destroy();template.Parent=particles
-- Fire starts/stops only on authoritative channel milestones and respects pause/speed.
start(b,'FireBreathe');local fire=b.Head.Dominus.Fire.Flame.Fire
step(.299);assert(not fire.Enabled)
event('ChannelStart',b,'FireBreathe');assert(fire.Enabled and b.HumanoidRootPart.Fire.IsPlaying)
speed.Value=0;step(10);assert(b.HumanoidRootPart.Fire.Paused and fire.Enabled)
speed.Value=2;step(.01);assert(not b.HumanoidRootPart.Fire.Paused and b.HumanoidRootPart.Fire.PlaybackSpeed==2)
event('ChannelEnd',b,'FireBreathe');assert(not fire.Enabled and not b.HumanoidRootPart.Fire.IsPlaying and not b.HumanoidRootPart.Fire.Looped and b.HumanoidRootPart.Fire.PlaybackSpeed==1.25)
event('End',b,'FireBreathe');step(.01)
-- A stale End cannot interrupt a newer cast, and source death removes every loop.
speed.Value=1;local old=id;start(b,'FireBreathe');event('ChannelStart',b,'FireBreathe');event('End',b,'FireBreathe',nil,old)
assert(fire.Enabled)
b.EnemyStats.Health.Value=0;step(.01)
assert(not fire.Enabled and not b.HumanoidRootPart.Fire.IsPlaying and connections(beat)==0)
b.EnemyStats.Health.Value=250000
start(b,'EMP');step(.6);event('Impact',b,'EMP');assert(b.Torso.EMPATTACH.EMP1.Enabled and b.Torso.EMPATTACH.EMP2.Enabled)
step(.551);assert(not b.Torso.EMPATTACH.EMP1.Enabled and not b.Torso.EMPATTACH.EMP2.Enabled)
event('End',b,'EMP');step(.01)
start(b,'ShieldRegen');event('Impact',b,'ShieldRegen');assert(b.Torso.Regeneration.Emitted==30)
event('End',b,'ShieldRegen');step(.01)
-- Weapon swap at .5, five-second beam window, return at 6.2, no second root mover.
start(b,'Rage');local originalRoot=b.PrimaryPart.CFrame
step(.5);event('Impact',b,'Rage')
assert(b.Sword.Handle.Transparency==1 and b.BackSword.Blade.Transparency==0)
step(.5);event('ChannelStart',b,'Rage')
local laser=b.Weapon.Handle.Laser
assert(laser.Enabled and laser.Attachment0==b.Weapon.Handle.Start and laser.Attachment1.Parent.Name=='SwordmasterLaserEnd')
step(5);assert(not laser.Enabled and not visual:FindFirstChild('SwordmasterLaserEnd'))
step(.2);assert(b.Sword.Handle.Transparency==.25 and b.BackSword.Blade.Transparency==1)
assert(b.PrimaryPart.CFrame==originalRoot,'FX script competed with EnemyRenderer for root rotation')
event('End',b,'Rage');step(.01);assert(connections(beat)==0)
start(b,'Rage');step(.6);event('ChannelStart',b,'Rage');b.Parent=nil;step(.01)
assert(not laser.Enabled and b.Sword.Handle.Transparency==.25 and b.BackSword.Blade.Transparency==1 and #visual:GetChildren()==0 and connections(beat)==0)
b.Parent=mobs
-- Missing optional visual assets leave combat independent and clean.
template.Parent=nil;start(b,'SwordThrow');event('SwordLaunch',b,'SwordThrow',{Id=1,To=V.new(1,0,0),Duration=.15});assert(#swords()==0)
running.Value=false;step(.1);assert(connections(beat)==0 and #visual:GetChildren()==0)
clientScript.Destroying:Fire();assert(connections(remote.OnClientEvent)==0)
-- Motion starts and ends on the original heading, accelerates and decelerates.
assert(motion.Angle('Rage',1)==0 and motion.Angle('Rage',6)==0 and motion.Angle('SwordSpin',.3)==0 and motion.Angle('SwordSpin',.85)==0)
local first=math.abs(motion.Angle('Rage',1.01));local middle=math.abs(motion.Angle('Rage',3.51)-motion.Angle('Rage',3.50))
local last=math.abs(motion.Angle('Rage',5.99)+math.pi*12)
assert(first<middle/100 and last<middle/100 and motion.Angle('SwordSpin',.4)<0)
'''
code+='\n'+locks+r'''
local stops,walks=0,0
local task={spawn=function(fn) fn() end}
local events=events
local AnimationStates,PendingAnimationPlay,AnimationRequestSerial={},{},{}
local walkTrack=node('AnimationTrack','Walk');walkTrack.Looped=true;walkTrack:Play()
AnimationStates[b]={Tracks={Walk=walkTrack}}
local function playAnimation(model,name)
 assert(name=='Walk' and not doombringerCasting(model));walks+=1;walkTrack:Play()
end
'''+stopper+r'''
local originalStop=stopAllModelAnimationTracks
stopAllModelAnimationTracks=function(...) stops+=1;originalStop(...) end
'''+handler+r'''
running.Value=true
b:SetAttribute('SwordmasterAbilityActive',true)
assert(doombringerCasting(b),'late observer did not honor replicated cast lock')
remote.OnClientEvent:Fire('Start',b,'Rage',nil,20);assert(stops==1 and doombringerCasting(b))
remote.OnClientEvent:Fire('End',b,'Rage',nil,19);assert(doombringerCasting(b) and walks==0)
remote.OnClientEvent:Fire('End',b,'Rage',nil,20);assert(not doombringerCasting(b) and walks==1)
-- No optional track: retain Walk and its current playback position throughout regen.
walkTrack.TimePosition=.42
b:SetAttribute('SwordmasterAnimationActive',false)
remote.OnClientEvent:Fire('Start',b,'ShieldRegen',{BlockWalk=false},21)
assert(stops==1 and walkTrack.IsPlaying and walkTrack.TimePosition==.42 and not doombringerCasting(b))
remote.OnClientEvent:Fire('End',b,'ShieldRegen',nil,21)
assert(walks==1 and walkTrack.IsPlaying and walkTrack.TimePosition==.42,'optional regen restarted Walk')
-- A late observer uses the server attribute even before its Start packet arrives.
local observer=boss();observer:SetAttribute('SwordmasterAbilityActive',true);observer:SetAttribute('SwordmasterAnimationActive',false)
assert(not doombringerCasting(observer),'missing optional track blocked a late observer')
observer:SetAttribute('SwordmasterAnimationActive',true);assert(doombringerCasting(observer))
-- A newer normal cast still stops Walk; a stale optional End cannot unlock it.
remote.OnClientEvent:Fire('Start',b,'Rage',{BlockWalk=true},22)
assert(stops==2 and not walkTrack.IsPlaying and doombringerCasting(b))
remote.OnClientEvent:Fire('End',b,'ShieldRegen',nil,21);assert(doombringerCasting(b) and not walkTrack.IsPlaying)
remote.OnClientEvent:Fire('End',b,'Rage',nil,22);assert(walkTrack.IsPlaying and walks==2)
-- Optional animation present: use its replacement track and restore Walk at the end.
remote.OnClientEvent:Fire('Start',b,'ShieldRegen',{BlockWalk=true},23)
assert(stops==3 and not walkTrack.IsPlaying and doombringerCasting(b))
remote.OnClientEvent:Fire('End',b,'ShieldRegen',nil,23);assert(walkTrack.IsPlaying and walks==3)

print('Swordmaster presentation passed: throw hide/recall, tip-first launch/rain/recall with pivot compensation, DemoExplosion, bounded FX, fire/EMP/regen timing, pause/speed, weapon swap, beam cleanup, motion easing, cached-animation ownership, optional-regen Walk preservation and stale packet guards')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'swordmaster-presentation.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
