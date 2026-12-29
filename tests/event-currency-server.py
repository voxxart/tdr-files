"""Run actual drop service, wallet, datastore load and disconnect save with mocks."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
paths={'loader':'ServerScriptService/Simulation/ProfileLoader.luau','matchCrates':'ServerScriptService/Simulation/MatchCrateRewards.luau','crateDefinitions':'ReplicatedStorage/GameModules/CrateDefinitions.luau','crateProfile':'ReplicatedStorage/GameModules/CrateProfile.luau','hidden':'ReplicatedStorage/GameModules/HiddenWaveRules.luau','modifiers':'ReplicatedStorage/GameModules/ModifierRewardPolicy.luau','purchase':'ServerScriptService/TimescaleSystem/Purchase.luau','service':'ServerScriptService/EventCurrencySystem/Service.luau','wallet':'ServerScriptService/EventCurrencySystem/Wallet.luau','quota':'ServerScriptService/EventCurrencySystem/Quota.luau','store':'ServerScriptService/EventCurrencySystem/DropStore.luau','assets':'ReplicatedStorage/GameModules/EventCurrencyAssets.luau','datastore':'ServerScriptService/Datastore.server.luau'}
code='local sources={}\n'+'\n'.join('sources.'+k+'=[====['+(root/'Tower Defense R'/v).read_text()+']====]' for k,v in paths.items())+r'''
local function signal()
 local s={Entries={}}
 function s:Connect(fn) table.insert(self.Entries,fn); return {Connected=true} end
 function s:Fire(...) for _,fn in self.Entries do fn(...) end end
 return s
end
local function node(class,name)
 local n={Class=class,Name=name or class,Children={},Attributes={},Value=0}
 setmetatable(n,{__index=function(self,key) return rawget(self,key) or self.Children[key] end,__newindex=function(self,key,value)
 if key=='Parent' then rawset(self,key,value); if value and value.Children then value.Children[self.Name]=self end else rawset(self,key,value) end end})
 function n:IsA(kind) return self.Class==kind or kind=='BasePart' and self.Class=='Part' end
 function n:FindFirstChild(key) return self[key] end
 function n:WaitForChild(key) return assert(self[key],key) end
 function n:FindFirstChildWhichIsA(kind) for _,c in self.Children do if c:IsA(kind) then return c end end end
 n.FindFirstChildOfClass=n.FindFirstChildWhichIsA
 function n:GetChildren() local list={} for _,c in self.Children do table.insert(list,c) end return list end
 function n:SetAttribute(key,value) self.Attributes[key]=value end
 function n:FireAllClients(ops) self.Broadcasts=self.Broadcasts or {}; table.insert(self.Broadcasts,ops) end
 function n:FireClient(player,ops) self.Private=self.Private or {}; table.insert(self.Private,{Player=player,Ops=ops}) end
 return n
end
local function add(parent,class,name) local n=node(class,name); n.Parent=parent; return n end
local vec
vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z,Lerp=function(self,b,a) return vec(self.X+(b.X-self.X)*a,self.Y+(b.Y-self.Y)*a,self.Z+(b.Z-self.Z)*a) end,
 Dot=function(self,b) return self.X*b.X+self.Y*b.Y+self.Z*b.Z end},{__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end,__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end}) end
local rep=node('Folder'); local gm=add(rep,'Folder','GameModules'); gm.EventCurrencyConfig='config'; gm.EventCurrencyAssets='assets';gm.QuestEngine='quests';gm.DailyQuests='daily';gm.WeeklyQuests='weekly';gm.AchievementData='achievements';gm.HiddenWaveRules='hidden';gm.CrateProfile='crateProfile';gm.CrateDefinitions='crateDefinitions'
local events=add(rep,'Folder','Events'); add(events,'RemoteEvent','ExitGame')
local functions=add(rep,'Folder','Functions'); add(functions,'RemoteFunction','GetMedalStatus'); add(functions,'RemoteFunction','GetData')
events.ExitGame.OnServerEvent=signal()
local particle=add(rep,'Folder','Particle'); local currencyFolder=add(particle,'Folder','EventCurrency'); local asset=add(currencyFolder,'Model','Current'); add(asset,'Part','Coin')
local players=node('Players'); players.PlayerAdded=signal(); players.PlayerRemoving=signal(); local roster={}
function players:GetPlayers() return roster end
local function player(id,x)
 local p=node('Player','Player'..id); p.UserId=id; p.Parent=players
 local ch=node('Model'); local root=add(ch,'Part','HumanoidRootPart'); root.Position=vec(x,1,0)
 local h=add(ch,'Humanoid','Humanoid'); h.Health=100; p.Character=ch
 function p:Kick() error('unexpected kick') end
 return p
end
local p1,p2=player(1,100),player(2,100); roster={p1,p2}
local beat=signal(); local now,generation=0,1
local running=true
local world=node('Workspace'); world.Info=node('Folder','Info'); world.Info.GameSpeed={Value=1}
world.Info.Message={Value='',Changed=signal()};world.Info.GameRunning={Value=true,Changed=signal()};world.Info.Gamemode={Value='Easy'}
function world:Raycast(origin) return {Position=vec(origin.X,0,origin.Z),Normal=vec(0,1,0)} end
function world:GetPartBoundsInBox() return {} end
local match={Capture=function() return generation end,Now=function() return now end,IsCurrent=function(g) return running and g==generation end}
local config={QuotasEnabled=false,Enabled=true,CurrencyKey='EventCurrency',DropChance=1,MinAmount=3,MaxAmount=3,Lifetime=10,PickupRadius=6,LaunchDuration=0.5,BounceDuration=0.2,ScatterMin=0,ScatterMax=0,GroundOffset=0,MaxActiveDrops=2,PickupHz=20,PickupDelay=0.15,PickupMaxHeight=8}
local profiles={[1]={Coins=100,EventCurrency=10},[2]={Coins=200}}
local writes=0; local reads=0; local stored={}
local db={GetAsync=function(_,id,options)
 assert(options and options:IsA('DataStoreGetOptions') and options.UseCache==false,'profile reads must use an Instance-created uncached DataStoreGetOptions')
 reads+=1;return profiles[tonumber(id)] end,UpdateAsync=function(_,id,fn) writes+=1; stored[id]=fn() end}
local loaded={metrics={Commit=function() end},quests={Ensure=function() end},daily={},weekly={},achievements={},config=config,match=match,rewards={ApplyXP=function(amount) return amount end}}
local game={ReplicatedStorage=rep,ServerScriptService={TimescaleSystem={Purchase='purchase'},Simulation={ProfileLoader='loader',MatchCrateRewards='matchCrates',MatchService='match',MatchRewards='rewards',ModifierRewards='modifiers',QuestMetrics='metrics'},EventCurrencySystem={Wallet='wallet'}}}
function game:GetService(key)
 if key=='ReplicatedStorage' then return rep elseif key=='Players' then return players elseif key=='RunService' then return {Heartbeat=beat,IsStudio=function() return true end}
 elseif key=='HttpService' then return {GenerateGUID=function() return 'test-session' end,JSONEncode=function() return '{}' end}
 elseif key=='DataStoreService' then return {GetDataStore=function() return db end,GetRequestBudgetForRequestType=function() return 100 end} end
end
function game:BindToClose(fn) self.Closing=fn end
local parent={Wallet='wallet',DropStore='store',Quota='quota',Ground='ground'}
local env=setmetatable({game=game,workspace=world,script={Parent=parent},_G={},Instance={new=node},Vector3={new=vec},CFrame={new=function(p) return {Position=p} end},OverlapParams={new=function() return {} end},RaycastParams={new=function() return {} end},Enum={DataStoreRequestType={GetAsync='GetAsync'},RaycastFilterType={Include=1}},
 Random={new=function() return {NextNumber=function(_,a,b) return a or 0 end,NextInteger=function(_,a) return a end} end},task={spawn=function(fn,...) if select('#',...)>0 then fn(...) end end,wait=function() end}},{__index=getfenv()})
local function load(id) if loaded[id] then return loaded[id] end; local fn=assert(loadstring(assert(sources[id],id))); setfenv(fn,env); local result=fn(); loaded[id]=result; return result end
env.require=load
load('datastore'); players.PlayerAdded:Fire(p1); players.PlayerAdded:Fire(p2)
assert(reads==2 and p1.Attributes.DataLoaded==true and p2.Attributes.DataLoaded==true,'profile startup did not complete exactly once per player')
local wallet=loaded.wallet
assert(wallet.CanCredit(p1) and p1.Attributes.EventCurrencyBalance==10)
local service=load('service')
local map=node('Folder')
assert(service.TryDrop(vec(0,3,0),map,3)); assert(service.TryDrop(vec(0,3,0),map,3)); assert(not service.TryDrop(vec(0,3,0),map,3))
local function step(dt) now+=dt*world.Info.GameSpeed.Value; beat:Fire(dt) end
step(0.05)
local event=events.EventCurrency
assert(#event.Broadcasts==1 and #event.Broadcasts[1]==2)
local snap=events.EventCurrencySnapshot.OnServerInvoke(p1); assert(#snap==2)
p1.Character.HumanoidRootPart.Position=vec(0,1,0)
step(0.05); assert(profiles[1].EventCurrency==10,'short pickup grace must be respected')
step(0.06); assert(profiles[1].EventCurrency==16 and profiles[2].EventCurrency==0)
assert(service.GetDiagnostics().ActiveDrops==2,'personal collection must not remove another player copy')
step(0.2); assert(profiles[1].EventCurrency==16,'same player cannot claim twice')
p2.Character.HumanoidRootPart.Position=vec(0,1,0)
step(0.1); assert(profiles[2].EventCurrency==6 and service.GetDiagnostics().ActiveDrops==0)
assert(writes==0,'pickups must not issue datastore calls')
local total1,total2=0,0
for _,message in event.Private do for _,op in message.Ops do assert(op.Kind=='Collect'); if message.Player==p1 then total1+=op.Amount else total2+=op.Amount end end end
assert(total1==6 and total2==6)
-- Last-copy retirement, expiration, pause, match cancellation, missing asset, disabled/chance zero.
p1.Character.HumanoidRootPart.Position=vec(100,1,0); p2.Character.HumanoidRootPart.Position=vec(100,1,0)
assert(service.TryDrop(vec(0,3,0),map,3)); world.Info.GameSpeed.Value=0; step(50); assert(service.GetDiagnostics().ActiveDrops==1)
world.Info.GameSpeed.Value=1; step(11); assert(service.GetDiagnostics().ActiveDrops==0)
assert(service.TryDrop(vec(0,3,0),map,3)); running=false; step(0.1); assert(service.GetDiagnostics().ActiveDrops==0)
running=true; generation+=1; config.Enabled=false; assert(not service.TryDrop(vec(0,3,0),map,3)); config.Enabled=true
config.DropChance=0; assert(not service.TryDrop(vec(0,3,0),map,3)); config.DropChance=1
-- Existing raw disconnect path saves currency without applying match rewards.
players.PlayerRemoving:Fire(p1)
assert(writes==1 and stored[1].EventCurrency==16 and stored[1].Coins==100 and env._G.DataStore.GetPlayerData(p1)==nil)
assert(not wallet.Dirty(p1))
roster={p2}
config.QuotasEnabled=true; config.ModeQuotas={Easy=8,Normal=13,Hard=17}; config.CompleteQuotaOnVictory=true
generation+=1; service.BeginMatch('Easy',generation)
assert(service.TryDrop(vec(0,3,0),map,3)); assert(service.TryDrop(vec(0,3,0),map,3))
p2.Character.HumanoidRootPart.Position=vec(0,1,0); step(0.8)
assert(service.GetProgress(p2).Collected==6)
assert(service.TryDrop(vec(0,3,0),map,3))
local personalDrop=events.EventCurrencySnapshot.OnServerInvoke(p2)
assert(#personalDrop==1 and personalDrop[1].Amounts['2']==2,'last pile must be trimmed to remaining quota')
step(0.8); assert(service.GetProgress(p2).Collected==8 and profiles[2].EventCurrency==14)
assert(not service.TryDrop(vec(0,3,0),map,3) and service.CompleteVictory(generation)==0)
generation+=1; service.BeginMatch('Normal',generation)
p2.Character.HumanoidRootPart.Position=vec(100,1,0)
assert(service.TryDrop(vec(0,3,0),map,3)); step(11); assert(service.GetProgress(p2).Outstanding==0)
assert(service.TryDrop(vec(0,3,0),map,3)); p2.Character.HumanoidRootPart.Position=vec(0,1,0); step(0.8)
assert(service.GetProgress(p2).Collected==3)
assert(service.TryDrop(vec(0,3,0),map,3))
assert(service.CompleteVictory(generation)==0 and service.CompleteVictory(generation)==0)
assert(profiles[2].EventCurrency==17 and service.GetDiagnostics().ActiveDrops==0,'victory must not top up random drops, even with legacy completion setting enabled')
generation+=1; service.BeginMatch('Hard',generation)
assert(service.TryDrop(vec(0,3,0),map,3)); running=false; step(0.1)
assert(profiles[2].EventCurrency==17,'defeat must not top up the quota')
running=true; generation+=1; service.BeginMatch('Easy',generation)
for _=1,3 do assert(service.TryDrop(vec(0,3,0),map,3)); step(0.8) end
assert(service.GetProgress(p2).Collected==8)
players.PlayerRemoving:Fire(p2); players.PlayerAdded:Fire(p2)
assert(not service.TryDrop(vec(0,3,0),map,3),'rejoining the same match must not reset earned quota')
-- A non-default key must publish the existing saved balance, not match earnings.
config.CurrencyKey='Pumpkins'; profiles[2].Pumpkins=1234
wallet.Publish(p2)
assert(p2.Attributes.EventCurrencyKey=='Pumpkins' and p2.Attributes.EventCurrencyBalance==1234)
assert(wallet.Credit(p2,7) and profiles[2].Pumpkins==1241 and p2.Attributes.EventCurrencyBalance==1241)
assert(profiles[2].EventCurrency==25,'changing the currency key must not mutate the old bank')
-- A generous horizontal radius must not shrink with HRP height or wait for bounces.
config.CurrencyKey='EventCurrency'; config.QuotasEnabled=false; config.PickupRadius=10
generation+=1; service.BeginMatch('Easy',generation)
local before=profiles[2].EventCurrency
p2.Character.HumanoidRootPart.Position=vec(9.9,3,0)
assert(service.TryDrop(vec(0,3,0),map,3)); step(0.1); assert(profiles[2].EventCurrency==before)
step(0.06); assert(profiles[2].EventCurrency==before+3,'pickup must begin near ten horizontal studs before bounce animation finishes')
p2.Character.HumanoidRootPart.Position=vec(9.9,9,0)
assert(service.TryDrop(vec(0,3,0),map,3)); step(0.2); assert(profiles[2].EventCurrency==before+3,'vertical separation still blocks collection from another floor')
p2.Character.HumanoidRootPart.Position=vec(9.9,8,0); step(0.05); assert(profiles[2].EventCurrency==before+6)
p2.Character.HumanoidRootPart.Position=vec(10.1,3,0)
assert(service.TryDrop(vec(0,3,0),map,3)); step(0.2); assert(profiles[2].EventCurrency==before+6,'outside horizontal radius must not credit')
p2.Character.HumanoidRootPart.Position=vec(10,3,0); step(0.05); assert(profiles[2].EventCurrency==before+9,'boundary entry must credit on the next 20 Hz check')
-- A full match of failed rolls can finish with zero drops and zero victory payout.
config.QuotasEnabled=true;config.DropChance=0
generation+=1;service.BeginMatch('Hard',generation)
local unchanged=profiles[2].EventCurrency
for _=1,100 do assert(not service.TryDrop(vec(0,3,0),map,3)) end
assert(service.CompleteVictory(generation)==0)
assert(profiles[2].EventCurrency==unchanged and service.GetProgress(p2).Dropped==0)
-- Purchasing persists the loaded profile without triggering match rewards.
profiles[2].Gems=800
local writeCount=writes
local receipt=functions.PurchaseTimescale.OnServerInvoke(p2,'Purchase')
assert(receipt.Success and receipt.Saved and profiles[2].Gems==300 and profiles[2].UnlockedTimescale==1)
assert(writes==writeCount+1 and stored[2].Gems==300 and stored[2].UnlockedTimescale==1)
assert(not loaded.purchase.Dirty(p2))
assert(functions.PurchaseTimescale.OnServerInvoke(p2,'Status').Owned)
assert(functions.PurchaseTimescale.OnServerInvoke(p2,'malicious')==nil)
print('Event currency server passed: personal claims, duplicate prevention, range/landing checks, caps, pause/expiry, cancellation, zero per-pickup saves, actual datastore load/disconnect persistence')
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau') as f:
 f.write(code); f.flush(); subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True,cwd=root)
