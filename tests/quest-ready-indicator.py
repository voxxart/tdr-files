"""Execute readiness summaries, passive subscriptions and the actual quest indicator UI."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R (Lobby)'
paths={'fixture':root/'tests/fixtures/settings-engine.luau','engine':base/'ReplicatedStorage/GameModules/QuestEngine.luau','service':base/'ServerScriptService/QuestSystem/Service.luau','ui':base/'StarterGui/MainGUI (THIS IS A SCREENGUI)/QuestMenu.client.luau'}
assert paths['engine'].read_bytes()==(root/'Tower Defense R/ReplicatedStorage/GameModules/QuestEngine.luau').read_bytes()
code='local sources={}\n'+''.join(f'sources.{k}=[====[{p.read_text()}]====]\n' for k,p in paths.items())
code+=r'''
local fixture=assert(loadstring(sources.fixture))();local signal=fixture.Signal
local function node(class,name,parent)
 local n=fixture.Node(class,name,parent);local basic=n.IsA
 local mt=getmetatable(n);local index=mt.__index
 mt.__index=function(self,key) if self.Props[key]==false then return false end;return index(self,key) end
 if class=='ImageLabel' then rawset(n,'IsA',function(self,kind) return kind=='GuiObject' or basic(self,kind) end) end
 return n
end
local now,wall=1000,0
local periods={Periods=function(t) return math.floor(t/86400),math.floor(t/604800),(math.floor(t/86400)+1)*86400,(math.floor(t/604800)+1)*604800 end}
local engineFn=assert(loadstring(sources.engine));setfenv(engineFn,setmetatable({script={Parent={QuestClock='clock'}},require=function() return periods end},{__index=getfenv()}));local Engine=engineFn()
local function quest(stat,goal) return {QuestRequirement='Complete goal',Difficulty=1,Progress={Stat=stat,Goal=goal},Rewards={'Coins'},RewardInputs={10}} end
local catalog={Daily={One=quest('Stats.Wins',2),Two=quest('Stats.Wins',2),Three=quest('Stats.Wins',2)},Weekly={Week=quest('Stats.Wins',3)},Achievements={Level=quest('Level',10),Wins=quest('Stats.Wins',10)},Crates={}}
local function fresh() return {Coins=0,Level=0,Stats={Wins=0},OwnedTowers={},OwnedSkins={}} end
local function agrees(data,id)
 local snap=Engine.Snapshot(data,id,now,catalog);local expected=false
 for _,kind in {'Daily','Weekly','Achievements'} do for _,row in snap[kind] do if row.Ready and not row.Claimed then expected=true end end end
 assert(Engine.HasClaimable(data,id,now,catalog)==expected,'summary disagreed with canonical snapshot')
 return expected
end
local data=fresh();assert(not agrees(data,1));data.Stats.Wins=2;assert(agrees(data,1))
for _,name in {'One','Two','Three'} do assert(Engine.Claim(data,1,now,catalog,'Daily',name,data.QuestLedger.Daily.Period)) end
assert(not agrees(data,1));data.Stats.Wins=3;assert(agrees(data,1))
assert(Engine.Claim(data,1,now,catalog,'Weekly','Week',data.QuestLedger.Weekly.Period));assert(not agrees(data,1))
data.Level=10;assert(agrees(data,1));assert(Engine.Claim(data,1,now,catalog,'Achievements','Level',0));assert(not agrees(data,1))
data.Stats.Wins=10;assert(agrees(data,1));assert(Engine.Claim(data,1,now,catalog,'Achievements','Wins',0));assert(not agrees(data,1))
now+=86400;assert(not agrees(data,1));data.Stats.Wins=12;assert(agrees(data,1))
-- Real service: hidden clients use a boolean summary, open clients receive rows.
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep)
for name,key in {QuestEngine='engine',DailyQuests='daily',WeeklyQuests='weekly',AchievementData='achievements',CrateDefinitions='crates'} do gm[name]=key end
local players=node('Players','Players');players.PlayerRemoving=signal()
local player=node('Player','Tester',players);player.UserId=1
local memory;local saveOK=true;local saves=0
local threads={}
local tasks={}
function tasks.wait(seconds) return coroutine.yield(seconds) end
function tasks.spawn(fn,...)
 local args=table.pack(...);local co=coroutine.create(function() fn(table.unpack(args,1,args.n)) end)
 local ok,err=coroutine.resume(co);assert(ok,err);table.insert(threads,co);return co
end
function tasks.cancel(co) if coroutine.status(co)=='suspended' then coroutine.close(co) end end
local catalogs={daily={One=quest('Stats.Wins',1000)},weekly={Week=quest('Stats.Wins',1000)},achievements=catalog.Achievements,crates={}}
local snapshots,checks=0,0
local snapshot=Engine.Snapshot;Engine.Snapshot=function(...) snapshots+=1;return snapshot(...) end
local hasClaimable=Engine.HasClaimable;Engine.HasClaimable=function(...) checks+=1;return hasClaimable(...) end
local deps={engine=Engine,daily=catalogs.daily,weekly=catalogs.weekly,achievements=catalogs.achievements,crates={}}
local warnings={}
local serviceEnv=setmetatable({game={GetService=function(_,name) return if name=='Players' then players else rep end},
 require=function(key) return assert(deps[key],key) end,Instance={new=function(class)
 local n=node(class,class);if class=='RemoteEvent' then n.OnClientEvent=signal();n.Sent={};function n:FireClient(_,payload) table.insert(self.Sent,payload);self.OnClientEvent:Fire(payload) end end;return n
 end},os={clock=function() return wall end,time=function() return now end},task=tasks,warn=function(text) table.insert(warnings,text) end},{__index=getfenv()})
local fn=assert(loadstring(sources.service));setfenv(fn,serviceEnv)
fn().Start(function() return memory end,function() saves+=1;return saveOK end)
local worker=threads[1];local request=rep.QuestRequest;local changed=rep.QuestState
local function tick()
 wall+=5;now+=5;local ok,err=coroutine.resume(worker);assert(ok,err)
end
function request:InvokeServer(...) return self.OnServerInvoke(player,...) end
-- Minimal real quest UI, including an authored indicator scale that must be preserved.
local gui=node('ScreenGui','MainGUI');gui.Enabled=true
local buttons=node('Frame','Buttons',gui);local questButton=node('Frame','Quests',buttons)
local indicator=node('ImageLabel','Indicator',questButton);local scale=node('UIScale','UIScale',indicator);scale.Scale=.8
local menu=node('Frame','QuestMenu',gui);menu.Visible=false
local daily=node('Frame','Daily',node('Frame','Quests',menu));local cards=node('Frame','Quests',daily)
local achievements=node('Frame','Achievements',menu)
local function template(parent)
 local frame=node('Frame','Template',parent);node('TextLabel','Quest',frame);node('TextLabel','Title',frame)
 node('Frame','Completed',frame);node('ImageButton','Claim',frame)
 node('TextLabel','Amount',node('Frame','Coins',node('Frame','Rewards',frame)))
end
template(cards);template(achievements)
for _,name in {'QuestButton','AchievementsButton','Close'} do node('ImageButton','Button',node('Frame',name,menu)) end
local sounds=node('Folder','Sounds',gui);node('Sound','Error',sounds);local confetti=node('Sound','Confetti',sounds)
local script=node('LocalScript','QuestMenu',gui);rawset(script,'FindFirstAncestorWhichIsA',function() return gui end)
local defs=node('ModuleScript','CrateDefinitions',gm)
local tweens={};local tweenService={}
function tweenService:Create(object,info,goals)
 local t={Object=object,Goals=goals,Info=info};table.insert(tweens,t)
 function t:Play() self.Playing=true;for k,v in self.Goals do self.Object[k]=v end end
 function t:Cancel() self.Playing=false;self.Cancelled=true end
 function t:Destroy() self.Destroyed=true end
 return t
end
local uiEnv=setmetatable({script=script,game={GetService=function(_,name) return if name=='TweenService' then tweenService else rep end},
 require=function(module) assert(module==defs);return {} end,Instance={new=function(class) return node(class,class) end},
 task=tasks,workspace={GetServerTimeNow=function() return now end},TweenInfo={new=function(...) return table.pack(...) end},
 Enum={EasingStyle={Sine='Sine'},EasingDirection={InOut='InOut'}},Color3={new=function(...) return {...} end,fromRGB=function(...) return {...} end},warn=function(text) table.insert(warnings,text) end},{__index=getfenv()})
local ui=assert(loadstring(sources.ui));setfenv(ui,uiEnv);ui()
assert(not indicator.Visible and #cards:GetChildren()==1 and snapshots==0 and checks==0,'hidden loading UI created cards or fetched rows')
-- Data becomes ready without opening the menu; only a tiny state-change event is sent.
memory=fresh();memory.Level=10;tick()
assert(indicator.Visible and snapshots==0 and #cards:GetChildren()==1 and #changed.Sent==1 and changed.Sent[1].Ready==true)
local function indicatorTweens()
 local count=0;local active=0;for _,t in tweens do if t.Object==scale then count+=1;if t.Playing then active+=1 end end end;return count,active
end
local first=tweens[1];assert(first.Object==scale and first.Info[4]==-1 and first.Info[5]==true)
local count,active=indicatorTweens();assert(count==1 and active==1)
for _=1,3 do tick() end
local nextCount,nextActive=indicatorTweens();assert(#changed.Sent==1 and nextCount==count and nextActive==1 and snapshots==0,'unchanged readiness resent/restarted work')
-- Opening gives full rows, preserves the existing indicator tween, and shows ready claims.
menu.Visible=true;assert(snapshots==1 and achievements.Level and indicator.Visible)
nextCount,nextActive=indicatorTweens();assert(nextCount==1 and nextActive==1)
tick();assert(changed.Sent[#changed.Sent].Achievements and snapshots==2)
menu.Visible=false;local before=snapshots;tick();assert(snapshots==before and indicator.Visible and first.Playing)
-- A failed save remains claimable/pulsing; a successful retry clears the last reward.
wall+=1;menu.Visible=true
saveOK=false;wall+=1;achievements.Level.Claim.Activated:Fire()
assert(saves==1 and indicator.Visible and not first.Destroyed and memory.QuestLedger.Achievements.Level)
menu.Visible=false;tick();assert(indicator.Visible and first.Playing,'pending save lost its retry indicator')
saveOK=true;wall+=1;menu.Visible=true;wall+=1;achievements.Level.Claim.Activated:Fire()
assert(saves==2 and not indicator.Visible and first.Cancelled and first.Destroyed and scale.Scale==.8 and confetti.PlayCalls==1)
-- Achievement progress while closed activates a new pulse; hidden parents pause it.
menu.Visible=false;memory.Stats.Wins=10;tick();assert(indicator.Visible)
local total,playing=indicatorTweens();assert(total==2 and playing==1)
gui.Enabled=false;total,playing=indicatorTweens();assert(playing==0 and scale.Scale==.8)
gui.Enabled=true;total,playing=indicatorTweens();assert(total==3 and playing==1)
questButton.Visible=false;total,playing=indicatorTweens();assert(playing==0)
questButton.Visible=true;total,playing=indicatorTweens();assert(total==4 and playing==1)
-- Already claimed rows never activate the badge, even if a malformed row says Ready.
changed.OnClientEvent:Fire({Daily={},Weekly={},Achievements={{Ready=true,Claimed=true}}})
assert(not indicator.Visible and scale.Scale==.8)
changed.OnClientEvent:Fire({Ready=true});assert(indicator.Visible)
local previousChecks=checks;script:Destroy()
assert(not indicator.Visible and scale.Parent==indicator and scale.Scale==.8 and not cards:FindFirstChild('One'))
total,playing=indicatorTweens();assert(playing==0)
tick();assert(checks==previousChecks,'destroyed UI did not unsubscribe')
-- Watch does not rate-limit the first snapshot; Close is accepted immediately afterward.
local p2=node('Player','Second',players);p2.UserId=2
local watched=request.OnServerInvoke(p2,'Watch');assert(watched.Ready)
local immediate=request.OnServerInvoke(p2,'Snapshot');assert(immediate.State)
request.OnServerInvoke(p2,'Close');local snapshotsBefore=snapshots;tick();assert(snapshots==snapshotsBefore)
request.OnServerInvoke(p2,'Unwatch');previousChecks=checks;tick();assert(checks==previousChecks)
-- Rapid unsubscribe/re-subscribe requests reuse a cached summary instead of rescanning.
request.OnServerInvoke(p2,'Watch');local afterFirst=checks
for _=1,50 do request.OnServerInvoke(p2,'Unwatch');request.OnServerInvoke(p2,'Watch') end
assert(checks==afterFirst,'subscription churn bypassed readiness work throttling')
request.OnServerInvoke(p2,'Unwatch')
-- If no UIScale was authored, the indicator creates and cleans up exactly its own.
scale:Destroy()
local replacement=node('LocalScript','QuestMenu2',gui);rawset(replacement,'FindFirstAncestorWhichIsA',function() return gui end)
uiEnv.script=replacement
local reload=assert(loadstring(sources.ui));setfenv(reload,uiEnv);reload()
local ownedScale=indicator:FindFirstChildWhichIsA('UIScale')
assert(ownedScale and ownedScale~=scale and indicator.Visible)
replacement:Destroy();assert(not ownedScale.Parent and not indicator.Visible)
previousChecks=checks;tick();assert(checks==previousChecks)
coroutine.close(worker)
print('Quest indicator passed: canonical daily/weekly/achievement readiness, closed-menu summaries, one pulse, no unchanged notifications, pending saves/claims, hidden-parent pause, baseline restoration and subscription cleanup')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'quest-ready-indicator.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
