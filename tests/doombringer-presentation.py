"""Execute real Doombringer FX, cached-animation ownership, and Reaper lightning dispatch."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R'
client=(base/'StarterPlayer/StarterPlayerScripts/MinibossAbilities/Doombringer.client.luau').read_text()
settings=(base/'ReplicatedStorage/GameModules/DoombringerSettings.luau').read_text()
animations=(base/'StarterPlayer/StarterPlayerScripts/Animations.client.luau').read_text()
locks=animations[animations.index('local DoombringerAnimationLocks ='):animations.index('local PreloadingAnimationIds =')]
stop=animations[animations.index('local function stopAllModelAnimationTracks('):animations.index('local function handleReaperAbilityAnimation(')]
a=animations.index('function playAnimation(object, animName, bypassReaperCast)')
guard=animations[a:animations.index('\n\tif enemyAnimationBudget and enemyAnimationBudget:Request(',a)]+'\n return true\nend\n'
a=animations.index('-- Stop only cached local tracks.')
handler=animations[a:animations.index('-- Reaper TOWER max-summon animation.',a)]
reaper=(base/'StarterPlayer/StarterPlayerScripts/Towers/Reaper.client.luau').read_text()
a=reaper.index('Remote.OnClientEvent:Connect(function(action, data, duration, radius)')
lightning=reaper[a:reaper.index('-- REAPER TOWER MAX-SUMMON LIGHTNING',a)]
code='local engine=(function()\n'+(root/'tests/fixtures/settings-engine.luau').read_text()+'\nend)()\n'
code+='local Settings=(function()\n'+settings+'\nend)()\n'
code+=r'''
local node,signal=engine.Node,engine.Signal
local function value(parent,name,v) local n=node('NumberValue',name,parent);n.Value=v;return n end
local vec
vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z},{__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end}) end
local world=node('Workspace','Workspace');local info=node('Folder','Info',world);local visual=node('Folder','Visual',world)
value(info,'GameSpeed',1);value(info,'GameRunning',true)
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep);local settingsModule=node('ModuleScript','DoombringerSettings',gm);local missileModule=node('ModuleScript','DoombringerMissileVisuals',gm)
local events=node('Folder','Events',rep);local doom=node('Folder','DoombringerEvents',events);local ability=node('RemoteEvent','Ability',doom);ability.OnClientEvent=signal()
local particles=node('Folder','Particle',rep);local slam=node('BasePart','Slam',particles)
local beat=signal();local script=node('LocalScript','DoombringerFX')
local task={spawn=function(fn) fn() end,wait=function() end}
local missileMock={Work=0}
function missileMock:HasWork() return self.Work>0 end
function missileMock:Launch(enemy,data) self.Work+=1;self.LastLaunch=data end
function missileMock:Impact(enemy,id,position,radius) self.Work=math.max(0,self.Work-1);self.LastImpact={id,position,radius} end
function missileMock:Step() end
function missileMock:Clear() self.Work=0 end
local missileClass={new=function() return missileMock end}
local env=setmetatable({game={GetService=function(_,name) if name=='ReplicatedStorage' then return rep elseif name=='RunService' then return {Heartbeat=beat} end;error(name) end},workspace=world,script=script,Vector3={new=vec},require=function(module) if module==missileModule then return missileClass end;assert(module==settingsModule);return Settings end},{__index=getfenv()})
local fn=assert(loadstring([====['''+client+r''']====]));setfenv(fn,env);fn()
local function enemy()
 local model=node('Model','Doombringer',world);local root=node('Part','HumanoidRootPart',model)
 for _,name in {'Spin','MingunSpray'} do
  local sound=node('Sound',name,root);sound.PlaybackSpeed=1.25
  rawset(sound,'Pause',function(self) self.IsPlaying=false;self.PauseCalls=(self.PauseCalls or 0)+1 end)
  rawset(sound,'Resume',function(self) self.IsPlaying=true;self.ResumeCalls=(self.ResumeCalls or 0)+1 end)
 end
 for _,entry in {{'ArmMinigun','Spin'},{'Gun','Handle'}} do
  local weapon=node('Model',entry[1],model);local handle=node('Part',entry[2],weapon);local start=node('Attachment','Start',handle)
  for _,name in {'Smoke','Spark','flash1'} do node('ParticleEmitter',name,start) end
 end
 return model
end
local function liveSignals(s)
 local count=0;for _,c in s.Entries do if c.Connected then count+=1 end end;return count
end
local model=enemy();local root=model.HumanoidRootPart;local muzzle=model.ArmMinigun.Spin.Start
ability.OnClientEvent:Fire('Start',model,'Minigun')
assert(root.Spin.IsPlaying and not root.MingunSpray.IsPlaying and not muzzle.Smoke.Enabled and liveSignals(beat)==1)
beat:Fire(.3);assert(not muzzle.Smoke.Enabled,'client must wait for authoritative firing impact')
ability.OnClientEvent:Fire('Impact',model,'Minigun')
assert(muzzle.Smoke.Enabled and root.MingunSpray.IsPlaying)
info.GameSpeed.Value=0;beat:Fire(5);assert(not root.Spin.IsPlaying and not root.MingunSpray.IsPlaying and root.Spin.PauseCalls==1)
info.GameSpeed.Value=1.5;beat:Fire(.1);assert(root.MingunSpray.IsPlaying and root.MingunSpray.PlaybackSpeed==1.5 and root.MingunSpray.ResumeCalls==1)
ability.OnClientEvent:Fire('ChannelEnd',model,'Minigun')
assert(not muzzle.Smoke.Enabled and not root.Spin.IsPlaying and not root.MingunSpray.IsPlaying and not root.MingunSpray.Looped and root.MingunSpray.PlaybackSpeed==1.25)
ability.OnClientEvent:Fire('End',model,'Minigun');assert(liveSignals(beat)==0)
-- Railgun muzzle begins at impact, with no old .75 second client delay.
info.GameSpeed.Value=1
ability.OnClientEvent:Fire('Start',model,'Railgun')
local rail=model.Gun.Handle.Start;assert(not rail.Spark.Enabled)
ability.OnClientEvent:Fire('Impact',model,'Railgun');assert(rail.Spark.Enabled)
beat:Fire(.11);assert(rail.Spark.Enabled)
beat:Fire(.02);assert(not rail.Spark.Enabled)
ability.OnClientEvent:Fire('End',model,'Railgun');assert(liveSignals(beat)==0)
-- Slam effect stays cosmetic, bounded to the recovery tail and cleaned on interruption.
ability.OnClientEvent:Fire('Start',model,'Slam');ability.OnClientEvent:Fire('Impact',model,'Slam',vec(1,2,3))
assert(#visual:GetChildren()==1)
beat:Fire(.17);beat:Fire(.39);assert(#visual:GetChildren()==0)
ability.OnClientEvent:Fire('End',model,'Slam')
ability.OnClientEvent:Fire('Start',model,'Minigun');ability.OnClientEvent:Fire('Impact',model,'Minigun')
model.Parent=nil;beat:Fire(.01)
assert(not root.Spin.IsPlaying and not root.MingunSpray.IsPlaying and not muzzle.Smoke.Enabled and liveSignals(beat)==0)
model.Parent=world;ability.OnClientEvent:Fire('Start',model,'Minigun');info.GameRunning.Value=false;beat:Fire(.01)
assert(liveSignals(beat)==0 and not root.Spin.IsPlaying)
info.GameRunning.Value=true
ability.OnClientEvent:Fire('Start',model,'Scream')
local payload={Id=7,Position=vec(4,0,2),Radius=5}
ability.OnClientEvent:Fire('MissileLaunch',model,'Scream',payload)
ability.OnClientEvent:Fire('End',model,'Scream')
assert(missileMock.LastLaunch==payload and liveSignals(beat)==1,'cast End erased missiles still in flight')
ability.OnClientEvent:Fire('MissileImpact',model,'Scream',payload);beat:Fire(.01)
assert(missileMock.LastImpact[1]==7 and missileMock.LastImpact[3]==5 and liveSignals(beat)==0)
ability.OnClientEvent:Fire('MissileLaunch',model,'Scream',payload)
ability.OnClientEvent:Fire('MissileClear',model)
assert(not missileMock:HasWork() and liveSignals(beat)==0,'caster cancellation retained flights')
ability.OnClientEvent:Fire('Start',model,'Minigun');script.Destroying:Fire()
assert(liveSignals(beat)==0 and liveSignals(ability.OnClientEvent)==0)
-- Execute actual global animation lock/stop path. Server ability track is not cached locally.
local workspace=world
local typeof=typeof
local enemyAnimationBudget={Stop=function() end}
local PendingAnimationPlay,AnimationRequestSerial={},{}
local localWalk=node('AnimationTrack','Walk');localWalk.IsPlaying=true
local serverTrack=node('AnimationTrack','RailgunShot');serverTrack.IsPlaying=true
local AnimationStates={[model]={Tracks={Walk=localWalk}}}
local ActiveReaperTowerCasts={}
'''+locks+guard+stop+r'''
local originalPlay=playAnimation;local walks=0
playAnimation=function(object,name)
 if originalPlay(object,name) then assert(name=='Walk');walks+=1;return true end
end
'''+handler+r'''
model:SetAttribute('DoombringerAbilityActive',false)
ability.OnClientEvent:Fire('Start',model,'Railgun')
assert(not localWalk.IsPlaying and serverTrack.IsPlaying and not originalPlay(model,'Walk'),'client restarted or layered an ability')
model:SetAttribute('DoombringerAbilityActive',true)
ability.OnClientEvent:Fire('End',model,'Railgun')
assert(walks==1 and originalPlay(model,'Walk'),'stale replicated attribute blocked walking after End')
local joined=enemy();joined:SetAttribute('DoombringerAbilityActive',true)
assert(not originalPlay(joined,'Walk'),'late observer started walking under an active server ability')

localWalk.IsPlaying=true
ability.OnClientEvent:Fire('Start',model,'Summon')
assert(localWalk.IsPlaying and originalPlay(model,'Walk'),'mobile Summon must retain locomotion')
local joinedSummon=enemy();joinedSummon:SetAttribute('DoombringerAbilityActive',true);joinedSummon:SetAttribute('DoombringerCurrentAbility','Summon')
assert(originalPlay(joinedSummon,'Walk'),'late observer lost mobile Summon locomotion')
local stats=node('Folder','EnemyStats',model);value(stats,'Health',0)
local beforeWalks=walks
ability.OnClientEvent:Fire('End',model,'Scream')
assert(walks==beforeWalks,'dead boss restarted its walk animation')
-- Execute the real Reaper remote dispatch; Doombringer uses its exact LightningStrike function.
local Remote={OnClientEvent=signal()};local GameSpeedValue=info.GameSpeed
local strikes,warningsRemoved,yields={},0,0
local CONFIG={DoombringerColor='red',MainColor='blue'}
local function LightningStrike(position,speed,color) table.insert(strikes,{position,speed,color}) end
local function removeWarning() warningsRemoved+=1 end
local function createStrikeWarning() end
local function ElectrocuteCharacter() end
local typeof=function(v) return type(v)=='table' and v.X~=nil and 'Vector3' or typeof(v) end
task.wait=function() yields+=1 end
'''+lightning+r'''
local positions={};for i=1,9 do table.insert(positions,vec(i,0,0)) end
info.GameSpeed.Value=1.5;Remote.OnClientEvent:Fire('DoombringerStrikes',positions)
assert(#strikes==9 and strikes[1][1]==positions[1] and strikes[1][2]==1.5 and strikes[1][3]=='red' and CONFIG.MainColor=='blue' and warningsRemoved==0 and yields==2,'rage lightning did not reuse the existing renderer with a bounded burst')
print('Doombringer presentation passed: authoritative minigun/rail/slam effects, pause/speed, no lingering loops, cleanup, server-owned animation exclusivity/late observers, and exact Reaper lightning reuse without clearing warnings')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
