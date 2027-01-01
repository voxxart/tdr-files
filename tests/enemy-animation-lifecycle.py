"""Real animation request/cache/controller-replacement path must retain frost registration."""
from pathlib import Path
import subprocess
import tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R'
source=(base/'StarterPlayer/StarterPlayerScripts/Animations.client.luau').read_text()
start=source.index('local function getAnimationLevel(')
end=source.index('-- REAPER EXCLUSIVE ABILITY ANIMATIONS',start)
body=source[start:end]
pause_start=source.index('local function pauseModelAnimations(')
pause_end=source.index('ReplicatedStorage.Events.PauseAnimation.OnClientEvent',pause_start)
body+=source[pause_start:pause_end]
paths={'engine':root/'tests/fixtures/settings-engine.luau','budget':base/'ReplicatedStorage/GameModules/EnemyAnimationBudget.luau','visibility':base/'ReplicatedStorage/GameModules/ScreenVisibility.luau'}
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local engine=assert(loadstring(sources.engine))();local signal=engine.Signal
local function node(class,name,parent)
 local n=engine.Node(class,name,parent)
 rawset(n,'FindFirstChildOfClass',n.FindFirstChildWhichIsA)
 rawset(n,'GetFullName',function(self) return self.Name end)
 rawset(n,'AttributeChanged',signal())
 local setAttribute=n.SetAttribute
 rawset(n,'SetAttribute',function(self,name,value)
  local previous=self:GetAttribute(name);setAttribute(self,name,value)
  if previous~=value then self.AttributeChanged:Fire(name) end
 end)
 return n
end
local workspace=node('Workspace','Workspace');local mobs=node('Folder','Mobs',workspace)
local towers=node('Folder','Towers',workspace);node('Folder','Units',workspace)
local AnimationStates,PendingAnimationPlay,AnimationRequestSerial={},{},{}
local ActiveReaperTowerCasts,FrozenUnitAttackTracks,SpeedOverrides={},{},{}
local enemyAnimationBudget
local gameSpeed=1
local task={spawn=function() error('unexpected missing-asset worker') end,defer=function(fn) fn() end}
local Instance={new=function(class) return node(class) end}
local Enum={AnimationPriority={Idle=1,Core=0,Action=2}}
local function warmAnimationAsset() end
local function doombringerCasting() return false end
local warnings={}
local function warn(...) table.insert(warnings,table.concat({...},' ')) end
''' + body + r'''
local visibility=assert(loadstring(sources.visibility))()
local fn=assert(loadstring(sources.budget));setfenv(fn,setmetatable({script={Parent={ScreenVisibility='visibility'}},require=function() return visibility end},{__index=getfenv()}));local Budget=fn()
local camera={ViewportSize={X=1920,Y=1080},FieldOfView=70,CFrame={PointToObjectSpace=function(_,p) return p end}}
enemyAnimationBudget=Budget.new({IsEnemy=function(m) return m.Parent==mobs end,Camera=function() return camera end,
 Tracks=function(m) local s=AnimationStates[m];return s and s.Tracks end,
 Frozen=function(m) return m:GetAttribute('Frozen')==true end,WalkFactor=frostWalkFactor,
 Rate=function() return 1 end,Speed=updateTrackSpeed,Play=playAnimation,Fallback=function(m) playAnimation(m,'Walk') end})
local function rig(parent)
 local controller=node('AnimationController','AnimationController',parent)
 local animator=node('Animator','Animator',controller);animator.Loaded={}
 function animator:GetPlayingAnimationTracks()
  local playing={};for _,tr in self.Loaded do if tr.IsPlaying then table.insert(playing,tr) end end;return playing
 end
 function animator:LoadAnimation(asset)
  local tr=node('AnimationTrack',asset.Name);tr.Length=2;tr.Looped=true;tr.Speed=1
  rawset(tr,'Play',function(self) self.IsPlaying=true;self.Speed=1;self.PlayCalls=(self.PlayCalls or 0)+1 end)
  rawset(tr,'Stop',function(self) self.IsPlaying=false end)
  function tr:AdjustSpeed(v) self.Speed=v end
  table.insert(self.Loaded,tr);return tr
 end
 return controller,animator
end
local function assets(parent)
 local folder=node('Folder','Animations',parent)
 for i,name in {'Walk','Walk2','Attack','Idle'} do
  local asset=node('Animation',name,folder);asset.AnimationId='rbxassetid://'..i
 end
 return folder
end
local enemy=node('Model','Synthetic',mobs)
local rootPart=node('Part','HumanoidRootPart',enemy);rootPart.Position={X=0,Y=0,Z=-20};enemy.PrimaryPart=rootPart
local controller,animator=rig(enemy);local folder=assets(enemy)
local walk=assert(playAnimation(enemy,'Walk'));walk.TimePosition=.6
local record=assert(enemyAnimationBudget.ByModel[enemy]);assert(#enemyAnimationBudget.Records==1)
-- Request observes first. Replacing the controller during setAnimation used to
-- delete that registration, leaving the new track outside all frost checks.
local old=AnimationStates[enemy]
controller.Parent=nil;controller,animator=rig(enemy)
walk=assert(playAnimation(enemy,'Walk'))
assert(enemyAnimationBudget.ByModel[enemy]==record,'controller replacement removed the model from the freeze updater')
assert(old.Destroyed and not old.DestroyingConnection.Connected and not old.AttributeConnection.Connected and #enemyAnimationBudget.Records==1)
assert(old.Tracks and next(old.Tracks)==nil,'old tracks survived controller replacement')
for _,scale in {1,1.5,2} do
 gameSpeed=scale
 local previous=walk
 local old=AnimationStates[enemy]
 folder.Parent=nil;folder=assets(enemy)
 walk=assert(playAnimation(enemy,'Walk'));walk.TimePosition=.7
 assert(enemyAnimationBudget.ByModel[enemy]==record and #enemyAnimationBudget.Records==1)
 assert(old.Destroyed and previous.Destroyed and not old.AttributeConnection.Connected)
 enemy:SetAttribute('Frozen',true)
 enemyAnimationBudget:Step(1/60,scale)
 assert(walk.Speed==0 and walk.TimePosition==.7,'replacement Walk ignored freeze at '..scale)
 -- A second replacement during full freeze must not detach the frozen record.
 controller.Parent=nil;controller,animator=rig(enemy)
 local replacement=assert(playAnimation(enemy,'Walk2'))
 assert(replacement.Speed==0 and enemyAnimationBudget.ByModel[enemy]==record)
 enemy:SetAttribute('Frozen',false);enemy:SetAttribute('FreezeRatio',.9)
 enemyAnimationBudget:Step(1/60,scale)
 assert(math.abs(replacement.Speed-scale*.1)<1e-7,'replacement Walk2 lost partial frost')
 enemy:SetAttribute('FreezeRatio',0);enemyAnimationBudget:Step(1/60,scale)
 assert(replacement.Speed==scale)
 walk=replacement
end
-- Replication events must update the real cached track without a render-budget
-- step, timescale change, visibility check, or track restart.
for _,scale in {1,1.5,2} do
 gameSpeed=scale
 local attack=assert(playAnimation(enemy,'Attack'))
 local plays,position=walk.PlayCalls,walk.TimePosition
 for _,ratio in {.25,.5,.9,.999999} do
  enemy:SetAttribute('FreezeRatio',ratio)
  assert(math.abs(walk.Speed-scale*(1-ratio))<1e-10,'replicated partial frost waited for timescale/budget at '..scale)
  assert(attack.Speed==scale,'partial frost slowed a non-walk animation')
 end
 enemy:SetAttribute('Frozen',true)
 assert(walk.Speed==0 and attack.Speed==0,'replicated full freeze did not pause immediately')
 assert(walk.TimePosition==position and walk.PlayCalls==plays,'freeze restarted or sought the walk')
 enemy:SetAttribute('Frozen',false)
 assert(math.abs(walk.Speed-scale*.000001)<1e-10 and attack.Speed==scale,'thaw retained stale budget pause')
 assert(not enemyAnimationBudget:IsPaused(enemy),'thaw failed to refresh the budget clock')
 enemy:SetAttribute('FreezeRatio',0)
 assert(walk.Speed==scale)
 -- Deliberate ability pauses must survive frost replication.
 pauseModelAnimations(enemy)
 enemy:SetAttribute('FreezeRatio',.5);enemy:SetAttribute('Frozen',true);enemy:SetAttribute('Frozen',false)
 assert(walk.Speed==0 and attack.Speed==0,'frost replication undid an explicit pause')
 resumeModelAnimations(enemy)
 assert(walk.Speed==scale*.5 and attack.Speed==scale)
 enemy:SetAttribute('FreezeRatio',0)
end
-- Direct attribute refresh also reaches cached tracks if visibility registration
-- is temporarily absent; it must not create duplicate budget records.
enemyAnimationBudget:Remove(enemy)
enemy:SetAttribute('FreezeRatio',.75);assert(walk.Speed==gameSpeed*.25,'missing visibility registration blocked direct frost refresh')
enemy:SetAttribute('Frozen',true);assert(walk.Speed==0)
enemy:SetAttribute('Frozen',false);enemy:SetAttribute('FreezeRatio',0)
assert(walk.Speed==gameSpeed and #enemyAnimationBudget.Records==0)
enemyAnimationBudget:Observe(enemy)
record=assert(enemyAnimationBudget.ByModel[enemy])
-- Opt-in diagnostics inspect actual Animator tracks only when requested.
enemy:SetAttribute('DebugFrostAnimations',true)
enemy:SetAttribute('Frozen',true)
assert(#warnings==1 and string.find(warnings[1],'FrostAnimations122',1,true) and string.find(warnings[1],'Walk2=0',1,true))
enemy:SetAttribute('Frozen',false)
assert(#warnings==2 and string.find(warnings[2],'registered=true',1,true))
enemy:SetAttribute('DebugFrostAnimations',false)
enemy:SetAttribute('FreezeRatio',.1);assert(#warnings==2,'diagnostics logged without opt-in')
enemy:SetAttribute('FreezeRatio',0)
-- Hidden controller replacement invalidates old virtual track handles while
-- preserving pending walk requests and the frozen model clock.
enemy:SetAttribute('Frozen',true);enemyAnimationBudget:Step(0,gameSpeed)
rootPart.Position.X=1000;enemyAnimationBudget:Step(0,gameSpeed)
assert(#record.Virtual>0 and enemyAnimationBudget:Request(enemy,'Walk'))
local frozenAt=record.PauseAt
controller.Parent=nil;controller,animator=rig(enemy)
local hidden=assert(setAnimation(enemy,'Walk'));playLoadedTrack(enemy,'Walk',hidden)
assert(enemyAnimationBudget.ByModel[enemy]==record and #record.Virtual==0 and record.PauseAt==frozenAt)
assert(record.Pending and record.Pending.Name=='Walk')
rootPart.Position.X=0;enemyAnimationBudget:Step(0,gameSpeed)
assert(hidden.IsPlaying and hidden.Speed==0 and not hidden.Destroyed,'new hidden rig resumed an old or unfrozen track')
-- Playback completion also repairs a missing registration (e.g. an async retry
-- that loads a track without a fresh Request call).
enemyAnimationBudget:Remove(enemy);assert(not enemyAnimationBudget.ByModel[enemy])
local retry=assert(setAnimation(enemy,'Walk'));playLoadedTrack(enemy,'Walk',retry)
assert(enemyAnimationBudget.ByModel[enemy] and #enemyAnimationBudget.Records==1,'playback completion failed to re-register an enemy')
enemy:SetAttribute('Frozen',true);enemyAnimationBudget:Step(1/60,gameSpeed);assert(retry.Speed==0)
-- Permanent removal still releases registration and every state callback.
local finalState=AnimationStates[enemy];enemy:Destroy()
assert(not AnimationStates[enemy] and not enemyAnimationBudget.ByModel[enemy] and #enemyAnimationBudget.Records==0)
assert(finalState.Destroyed and not finalState.AncestryConnection.Connected and not finalState.AttributeConnection.Connected)
local tower=node('Model','Tower',towers);rig(tower);assets(tower)
local towerWalk=assert(playAnimation(tower,'Walk'));assert(not enemyAnimationBudget.ByModel[tower],'enemy recovery registered a tower')
local towerState=AnimationStates[tower]
tower:SetAttribute('FreezeRatio',.5);tower:SetAttribute('Frozen',true)
assert(towerWalk.Speed==gameSpeed,'enemy attribute listener refreshed a tower')
tower:SetAttribute('FreezeRatio',0);tower:SetAttribute('Frozen',false)
tower:SetAttribute('TowerLevel',1)
assert(towerWalk.Destroyed and towerState.Level==1 and towerState.Tracks['1:Idle'].IsPlaying,'shared attribute listener lost tower upgrades')
cleanupAnimationState(tower)
assert(not towerState.AttributeConnection.Connected)
print('Enemy animation lifecycle passed: direct replicated partial/full frost without frame/timescale changes at 1x/1.5x/2x, thaw/manual pauses, missing registration, opt-in diagnostics, replacement/retry/offscreen recovery, listener cleanup and tower upgrades')
'''
with tempfile.TemporaryDirectory() as directory:
 p=Path(directory)/'enemy-animation-lifecycle.luau';p.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(p)],check=True,cwd=root)
