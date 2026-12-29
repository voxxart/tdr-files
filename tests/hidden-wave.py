"""Run actual hidden-wave service, round controller and wave clocks together."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = root / 'Tower Defense R'
round_source = (base / 'ServerScriptService/Main/Round.luau').read_text()
start = round_source[round_source.index('function round.StartGame()'):round_source.index('\nfunction round.LoadMap()')]
# Only skip waves 1-31 in this fixture; retain the actual wave-32/33 controller.
start = start.replace('local wave = 1', 'local wave = 32')
definitions = round_source[round_source.index('function round.GetHard('):round_source.index('\nfunction round.GetInsane(')]
paths = {'hidden': 'ServerScriptService/Simulation/HiddenWaveService.luau',
         'rules': 'ReplicatedStorage/GameModules/HiddenWaveRules.luau',
         'waves': 'ServerScriptService/Simulation/WaveService.luau',
         'state': 'ServerScriptService/Simulation/WaveState.luau'}
sources = {key: (base / value).read_text() for key, value in paths.items()}
sources.update(start=start, definitions=definitions)
sources['engine'] = (root / 'tests/fixtures/settings-engine.luau').read_text()
code = 'local sources={}\n' + ''.join(f'sources.{key}=[====[{value}]====]\n' for key, value in sources.items())
code += r'''
local engine=assert(loadstring(sources.engine))();local node,signal=engine.Node,engine.Signal
local function add(parent,class,name,value) local n=node(class,name,parent);if value~=nil then n.Value=value end;return n end
local function vec(x,y,z) return setmetatable({X=x,Y=y or 0,Z=z or 0},{__sub=function(a,b) return {Magnitude=math.sqrt((a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2)} end}) end
local world=node('Workspace');local info=add(world,'Folder','Info')
for name,value in {GameRunning=false,GameSpeed=1,Message='',Wave=0,Timer='',Min=0,Sec=5,SkipTime=1,VoteSkipValue=0,Gamemode='Hard'} do add(info,'Value',name,value) end
info:SetAttribute('WaveDurationSeconds',5)
add(info,'BoolValue','ForceNextWaveInstant',false)
local time=add(info,'Folder','TotalGameTime');add(time,'Value','Minutes',0);add(time,'Value','Seconds',0)
local modifiers=add(info,'Folder','Modifiers');add(modifiers,'BoolValue','Last Life',true)
add(modifiers,'BoolValue','Death Wish',false);add(modifiers,'BoolValue','NoWaveReward',false)
local maps=add(world,'Folder','Map');local mobs=add(world,'Folder','Mobs')
function maps:FindFirstChildOfClass(class) return self:FindFirstChildWhichIsA(class) end
local players=node('Players');players.PlayerAdded=signal();players.PlayerRemoving=signal()
local roster={}
function players:GetPlayers() return roster end
for id=1,2 do
 local p=add(players,'Player','Player'..id);p.UserId=id;add(p,'NumberValue','Cash',200000)
 local character=node('Model');local root=add(character,'BasePart','HumanoidRootPart');root.Position=vec(0)
 add(character,'Humanoid','Humanoid').Health=100;p.Character=character;table.insert(roster,p)
end
local rep=node('ReplicatedStorage');local events=add(rep,'Folder','Events');local modules=add(rep,'Folder','GameModules')
local rulesModule=add(modules,'ModuleScript','HiddenWaveRules');rulesModule.Key='rules'
local templates=add(rep,'Folder','Mobs');local doom=add(templates,'Model','DOOM MK.X')
add(doom,'BasePart','HumanoidRootPart');local doomStats=add(doom,'Folder','EnemyStats')
for _,name in {'Health','MaxHealth','Speed','HipHeight'} do add(doomStats,'Value',name,100) end
local packets={}
local function remote(name)
 local r=add(events,'RemoteEvent',name)
 function r:FireAllClients(...) table.insert(packets,table.pack(name,...)) end
 function r:FireClient(...) table.insert(packets,table.pack(name,...)) end
 return r
end
for _,name in {'HiddenWave','SkipButton','SkipWaveHide','SetTextTime','FinalWave'} do remote(name) end
local now,wall,generation=0,0,0
local tasks,callbacks={},{}
local startWall=0
local Match={}
function Match.Begin() generation+=1;now=0;wall=startWall;info.GameRunning.Value=true;return generation end
function Match.Capture() return generation end
function Match.Now() return now end
function Match.IsCurrent(g) return g==generation and info.GameRunning.Value and info.Message.Value~='VICTORY' and info.Message.Value~='GAME OVER' end
function Match.Wait(g,seconds)
 local deadline=now+seconds
 repeat coroutine.yield(deadline) until not Match.IsCurrent(g) or now>=deadline
 return Match.IsCurrent(g)
end
function Match.After(g,seconds,fn) table.insert(callbacks,{Generation=g,Deadline=now+seconds,Fn=fn}) end
local function spawn(fn,...) table.insert(tasks,{Co=coroutine.create(fn),Deadline=now,Args=table.pack(...)}) end
local warnings={};local tweens={};local badges={};local victories=0
local lighting=node('Lighting');local game={ReplicatedStorage=rep,Lighting=lighting,
 ServerScriptService={Simulation={QuestMetrics='metrics'}},StarterGui={GameGui={Sounds={Countdown={Play=function() end}}}}}
function game:GetService(name)
 if name=='Players' then return players elseif name=='ReplicatedStorage' then return rep
 elseif name=='TweenService' then return {Create=function(_,part,timing,goal)
  local t={Part=part,Duration=timing.Time,Play=function() for key,value in goal do part[key]=value end end,Cancel=function(self) self.Cancelled=true end}
  table.insert(tweens,t);return t
 end}
 elseif name=='BadgeService' then return {UserHasBadgeAsync=function() return false end,AwardBadge=function(_,id,badge) table.insert(badges,{id,badge}) end}
 end
 error(name)
end
local loaded={match=Match,metrics={Begin=function() end,Finish=function() end}}
local env=setmetatable({game=game,workspace=world,Players=players,info=info,events=events,
 script={Parent={MatchService='match',WaveState='state'}},Instance={new=node},TweenInfo={new=function(seconds) return {Time=seconds} end},
 Color3={fromRGB=function(r,g,b) return {R=r,G=g,B=b} end,new=function(...) return {...} end},
 os={clock=function() return wall end},warn=function(text) table.insert(warnings,text) end,print=function() end,
 task={spawn=spawn}},{__index=getfenv()})
local function load(key)
 if loaded[key] then return loaded[key] end
 local fn=assert(loadstring(assert(sources[key],key)));setfenv(fn,env);local value=fn();loaded[key]=value;return value
end
env.require=function(module) return load(if type(module)=='table' then module.Key else module) end
local Rules=load('rules');local Hidden=load('hidden');local Waves=load('waves')
local runtimes={};local runtimeList={};local map;local prompt;local statue;local grass
local function makeMap(name)
 local old=maps:GetChildren();for _,m in old do m.Parent=nil end
 map=add(maps,'Folder',name or 'Valley')
 statue=add(map,'BasePart','HiddenWaveStatue');statue.Position=vec(0);statue.Color={R=1,G=2,B=3}
 prompt=add(statue,'ProximityPrompt','ProximityPrompt');prompt.Triggered=signal();prompt.MaxActivationDistance=10
 grass=add(map,'BasePart','Grass');grass.Color={R=4,G=5,B=6}
 return map
end
local mob={ArrowSpawn=function() end}
function mob.Spawn(name,count,delay,_,_,spawnMap)
 if name=='DOOM MK.X' then if not Match.Wait(generation,delay) then return end end
 for _=1,count do
  local m=add(mobs,'Model',name);local stats=add(m,'Folder','EnemyStats');add(stats,'Value','Health',100)
  local runtime={Name=name,Map=spawnMap,Model=m};runtimes[name]=runtime;table.insert(runtimeList,runtime)
 end
end
local round={LoadMap=function() return map end,LoadMode=function() return 'Hard' end}
env.round=round;env.mob=mob;env.ReplicatedStorage=rep
local define=assert(loadstring(sources.definitions));setfenv(define,env);define()
local authoredHard=round.GetHard
round.GetHard=function(wave,spawnMap,scoped)
 if wave==32 then scoped.Spawn('Swordmaster',1,0,1,1,spawnMap);scoped.Spawn('Escort',1,0,1,1,spawnMap)
 else authoredHard(wave,spawnMap,scoped) end
end
env.Readiness={WaitForOne=function() return true end,Countdown=function(seconds,active,update) update(seconds);local ok=Match.Wait(Match.Capture(),seconds);if ok then update(0) end;return ok and active() end}
env.Match=Match;env.Waves=Waves;env.HiddenWave=Hidden;env.HiddenRules=Rules;env.waveTiming={Hard={}}
env.EventCurrency={BeginMatch=function() end,CompleteVictory=function() victories+=1 end}
env.ServerStorage={Modes={FindFirstChild=function() return nil end}}
local init=assert(loadstring(sources.start));setfenv(init,env);init()
local function tick(dt)
 wall+=dt;now+=dt*info.GameSpeed.Value
 time.Minutes.Value=math.floor(wall/60);time.Seconds.Value=math.floor(wall)%60
 local list=callbacks;callbacks={}
 for _,entry in list do
  if Match.IsCurrent(entry.Generation) and now>=entry.Deadline then entry.Fn()
  elseif Match.IsCurrent(entry.Generation) then table.insert(callbacks,entry) end
 end
 Waves.Step()
 local length=#tasks
 for index=1,length do
  local t=tasks[index]
  if coroutine.status(t.Co)~='dead' and now+1e-7>=t.Deadline then
   local ok,deadline=coroutine.resume(t.Co,table.unpack(t.Args,1,t.Args.n));t.Args={n=0};assert(ok,deadline);t.Deadline=deadline or now
  end
 end
end
local function untilTrue(fn,limit)
 for _=1,limit or 1000 do if fn() then return end;tick(.05) end
 error('hidden-wave scheduler timeout')
end
local function begin(options)
 info.GameRunning.Value=false;info.Message.Value='';info.Wave.Value=0;info.GameSpeed.Value=1
 for _,m in mobs:GetChildren() do m.Parent=nil end
 runtimes={};runtimeList={};badges={};victories=0;packets={};warnings={};startWall=options and options.Seconds or 0
 makeMap(options and options.Map)
 modifiers['Last Life'].Value=not options or options.LastLife~=false
 for _,p in roster do p.Cash.Value=200000;p.Character.HumanoidRootPart.Position=vec(0);p.Character.Humanoid.Health=100 end
 spawn(round.StartGame)
 untilTrue(function() return info.Wave.Value==32 and runtimes.Swordmaster~=nil end)
end
local function kill(name,reachedBase)
 local r=assert(runtimes[name]);r.Dead=true;r.ReachedBase=reachedBase
 Hidden.RecordKill(r);r.Model.Parent=nil;runtimes[name]=nil
end
local function clearEscorts()
 for _,r in runtimeList do
  if r.Name~='DOOM MK.X' and r.Model.Parent==mobs then
   r.Dead=true;Hidden.RecordKill(r);r.Model.Parent=nil
   if runtimes[r.Name]==r then runtimes[r.Name]=nil end
  end
 end
end
local function bought() prompt.Triggered:Fire(roster[1]);assert(roster[1].Cash.Value==100000 and not prompt.Enabled) end
local function hiddenBadge()
 local count=0;for _,entry in badges do if entry[2]==1983420229696714 then count+=1 end end;return count
end

begin();assert(prompt.Enabled and not info:GetAttribute('HiddenWaveStarted'))
roster[1].Character.HumanoidRootPart.Position=vec(100);prompt.Triggered:Fire(roster[1]);assert(roster[1].Cash.Value==200000)
roster[1].Character.HumanoidRootPart.Position=vec(0);tick(.6)
roster[1].Cash.Value=99999;prompt.Triggered:Fire(roster[1]);assert(prompt.Enabled and roster[1].Cash.Value==99999)
roster[1].Cash.Value=200000;tick(.6);bought()
prompt.Triggered:Fire(roster[2]);assert(roster[2].Cash.Value==200000,'concurrent/duplicate purchases cannot debit another player')
assert(statue.Color.R==255 and statue.Color.G==0 and info:GetAttribute('HiddenWaveArmed'))
kill('Swordmaster');tick(.1);assert(info.Wave.Value==32 and info.GameRunning.Value,'escort must still be cleared')
info.ForceNextWaveInstant.Value=true
kill('Escort');local clearedAt=now
untilTrue(function() return info:GetAttribute('HiddenWaveStarted') end)
assert(info.Wave.Value==32 and info.Timer.Value=='00:05' and not Waves.State.Active and not info.ForceNextWaveInstant.Value,'secret transition enters a five-second countdown even with an instant-wave request')
info.GameSpeed.Value=0;local stoppedAt=now;for _=1,5 do tick(.1) end
assert(now==stoppedAt and info.Wave.Value==32,'intermission freezes during pause')
info.GameSpeed.Value=1;untilTrue(function() return info.Wave.Value==33 end)
assert(now-clearedAt>=5 and now-clearedAt<5.5,'wave 33 must wait five game seconds')
assert(info.GameRunning.Value and info.Message.Value~='VICTORY' and victories==0 and hiddenBadge()==0)
assert(roster[1].Cash.Value==850000 and roster[2].Cash.Value==950000,'exactly one evenly divided 1.5m cash pool')
assert(info.Min.Value==100 and info.Sec.Value==0 and Waves.State.Final and not Waves.State.Open,'secret timer overrides general fixture duration')
assert(grass.Color.R==56 and grass.Color.G==23 and grass.Color.B==23)
local grassDuration,statueDuration
for _,t in tweens do if t.Part==grass then grassDuration=t.Duration elseif t.Part==statue then statueDuration=t.Duration end end
assert(grassDuration==3 and statueDuration==2,'grass fade is three seconds while statue timing is retained')
assert(not modifiers['Death Wish'].Value,'lighting must not activate Death Wish combat/economy rules')
assert(not Hidden.TryStart());local paid=roster[1].Cash.Value
tick(.3);assert(info.GameRunning.Value and Waves.Pending>0,'queued DOOM spawn cannot cause an empty-wave victory')
untilTrue(function() return runtimes['DOOM MK.X']~=nil end)
local paused=now;info.GameSpeed.Value=0;for _=1,5 do tick(.1) end;assert(now==paused and info.GameRunning.Value)
info.GameSpeed.Value=1;kill('DOOM MK.X');tick(.1)
assert(info.GameRunning.Value and victories==0,'all wave-28 escorts must also be cleared')
clearEscorts();untilTrue(function() return info.Message.Value=='VICTORY' end)
assert(info:GetAttribute('HiddenWaveWon') and victories==1 and hiddenBadge()==2 and roster[1].Cash.Value==paid)

begin();bought();kill('Swordmaster');kill('Escort');untilTrue(function() return info.Wave.Value==33 end)
info.GameRunning.Value=false;info.Message.Value='GAME OVER';tick(.1)
assert(not info:GetAttribute('HiddenWaveWon') and hiddenBadge()==0 and not prompt.Enabled)

for _,options in {{LastLife=false},{Seconds=950},{Map='Other'}} do
 begin(options)
 if prompt.Enabled then bought() end
 kill('Swordmaster');kill('Escort');untilTrue(function() return info.Message.Value=='VICTORY' end)
 assert(info.Wave.Value==32 and not info:GetAttribute('HiddenWaveStarted') and hiddenBadge()==0)
end

begin();bought();kill('Swordmaster',true);kill('Escort');untilTrue(function() return info.Message.Value=='VICTORY' end)
assert(info.Wave.Value==32,'reaching base or external removal cannot count as defeating Swordmaster')

begin();local originalPrompt=prompt
tick(40);assert(not prompt.Enabled)
prompt.Triggered:Fire(roster[1]);assert(roster[1].Cash.Value==200000)
kill('Swordmaster');kill('Escort');untilTrue(function() return info.Message.Value=='VICTORY' end)
assert(info.Wave.Value==32 and hiddenBadge()==0,'expired/unpurchased prompt yields normal triumph')

-- No victory/badge if the secret boss leaves the map without being killed.
begin();bought();kill('Swordmaster');kill('Escort');untilTrue(function() return runtimes['DOOM MK.X']~=nil end)
kill('DOOM MK.X',true);clearEscorts();untilTrue(function() return info.Message.Value=='GAME OVER' end)
assert(not info:GetAttribute('HiddenWaveWon') and hiddenBadge()==0)

begin();bought();info.GameRunning.Value=false
begin();assert(not info:GetAttribute('HiddenWaveArmed') and not info:GetAttribute('HiddenWaveStarted') and not info:GetAttribute('HiddenWaveWon'))
originalPrompt.Triggered:Fire(roster[1]);assert(roster[1].Cash.Value==200000,'stale prompts cannot purchase in a new match')
-- A stale match deadline cannot close the new window; its own deadline still closes it.
local deadline=now+Rules.PromptWindow;tick(10);assert(prompt.Enabled);tick(deadline-now+.01);assert(not prompt.Enabled)
assert(Rules.Eligible('Hard','Valley',true,32,959.99) and not Rules.Eligible('Hard','Valley',true,32,960))

-- Missing content closes the prompt and preserves the ordinary ending without a charge.
doom.Parent=nil;begin();assert(not prompt.Enabled and #warnings==1)
prompt.Triggered:Fire(roster[1]);assert(roster[1].Cash.Value==200000)
kill('Swordmaster');kill('Escort');untilTrue(function() return info.Message.Value=='VICTORY' end)
assert(info.Wave.Value==32 and hiddenBadge()==0);doom.Parent=templates

-- Cancelling a secret intermission must not alter the replacement match.
begin();bought();kill('Swordmaster');kill('Escort')
untilTrue(function() return info:GetAttribute('HiddenWaveStarted') end)
assert(info.Wave.Value==32 and info.Timer.Value=='00:05')
info.GameRunning.Value=false;begin();tick(2)
assert(prompt.Enabled and not info:GetAttribute('HiddenWaveStarted') and not runtimes['DOOM MK.X'])

-- Cash is one fixed pool for solo, trio and squad too.
local originalRoster=table.clone(roster)
for _,count in {1,3,4} do
 roster={}
 for id=1,count do
  local p=originalRoster[id]
  if not p then
   p=add(players,'Player','Player'..id);p.UserId=id;add(p,'NumberValue','Cash',200000)
   local character=node('Model');add(character,'BasePart','HumanoidRootPart').Position=vec(0)
   add(character,'Humanoid','Humanoid').Health=100;p.Character=character
  end
  table.insert(roster,p)
 end
 begin();bought();kill('Swordmaster');kill('Escort');untilTrue(function() return info.Wave.Value==33 end)
 for index,p in roster do assert(p.Cash.Value==(if index==1 then 100000 else 200000)+1500000/count) end
 info.GameRunning.Value=false
end
assert(#warnings==0)
print('Hidden wave passed: actual Round/WaveService, statue range/funds/once-only debit/deadline, every eligibility gate, true Swordmaster kills, full clear, delayed DOOM spawn, 100-minute final timer, shared cash once, pause, success badge, defeat, restart and stale callbacks')
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau') as f:
    f.write(code)
    f.flush()
    subprocess.run(['/workspace/tools/luau-0.745/luau', f.name], check=True)
