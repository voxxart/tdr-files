"""Execute victory rolls, durable receipt merges, retries and the real match adapter."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R'
paths={'service':base/'ServerScriptService/Simulation/MatchCrateRewards.luau','profile':base/'ReplicatedStorage/GameModules/CrateProfile.luau','fixture':root/'tests/fixtures/settings-engine.luau'}
assert paths['profile'].read_bytes()==(root/'Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CrateProfile.luau').read_bytes()
code='local sources={}\n'+''.join(f'sources.{key}=[====[{path.read_text()}]====]\n' for key,path in paths.items())
code+=r'''
local fixture=assert(loadstring(sources.fixture))();local node=fixture.Node
local Profile=assert(loadstring(sources.profile))()
local env=setmetatable({},{__index=getfenv()});local chunk=assert(loadstring(sources.service));setfenv(chunk,env);local Service=chunk()
local catalog={Hallow={OnSale=true,Rewards={{Skin='A'}}},Lovely={OnSale=true,Rewards={{Skin='B'}}},Deluxe={OnSale=false,Rewards={{Skin='C'}}},Empty={OnSale=true,Rewards={}}}
local players=node('Players','Players')
players.PlayerAdded=fixture.Signal()
local function player(id)
 local p=node('Player','P'..id,players);p.UserId=id;return p
end
local p1,p2,p3=player(1),player(2),player(3)
local function fresh() return {Coins=100,Gems=50,OwnedSkins={},OwnedTowers={},CrateVersion=3,CrateInventory={Hallow={Earned=2,Paid=4}}} end
local memory,stored,published,warnings,queue={},{},{},{},{}
local wall,rolls,writes=0,0,0
local sequence,index={},1
local failBefore,failAfter=0,0
local store={}
function store:UpdateAsync(id,callback)
 writes+=1
 if failBefore>0 then failBefore-=1;error('save unavailable') end
 local original=Profile.Copy(stored[id])
 local first=callback(Profile.Copy(original))
 local second=callback(Profile.Copy(original)) -- Roblox can repeat a transform.
 if first and second then assert((first.CrateVersion or 0)==(second.CrateVersion or 0),'callback retry changed the grant') end
 stored[id]=second
 if failAfter>0 then failAfter-=1;error('save committed but acknowledgement lost') end
 return Profile.Copy(second)
end
local function roll()
 rolls+=1;local value=sequence[index];index+=1;assert(value~=nil,'unexpected roll');return value
end
local function drain()
 while #queue>0 do local fn=table.remove(queue,1);fn() end
end
local function wait(seconds) wall+=seconds or 0;drain() end
local options={Catalog=catalog,Profile=Profile,Store=store,GetData=function(p) return memory[p.UserId] end,Roll=roll,
 Publish=function(p,id,crates) published[p.UserId]={MatchId=id,Crates=Profile.Copy(crates)} end,
 Spawn=function(fn) table.insert(queue,fn) end,Wait=wait,Now=function() return wall end,Warn=function(text) table.insert(warnings,text) end}
local function new(values)
 memory={[1]=fresh(),[2]=fresh(),[3]=fresh()};stored=Profile.Copy(memory);published={};queue={};warnings={}
 sequence=values;index=1;rolls=0;writes=0;failBefore=0;failAfter=0
 return Service.new(options)
end
local function count(result,id)
 local amount=0;for _,crate in result.Crates do if crate==id then amount+=1 end end;return amount
end
-- Independent outcomes allow neither, either type separately, and both types.
for _,entry in {{.5,.5,0,0},{0,.5,1,0},{.5,0,0,1},{0,0,1,1}} do
 local service=new({entry[1],entry[2]})
 assert(service:Complete('win',true,'Hard',{p1,p1})) -- Duplicate roster entries do not roll twice.
 local result=service.Current[1]
 assert(rolls==2 and count(result,'Hallow')==entry[3] and count(result,'Lovely')==entry[4] and count(result,'Deluxe')==0)
 assert(not service:Complete('win',true,'Easy',{p1,p2}) and rolls==2 and service.Current[2]==nil,'terminal replay rerolled or enrolled a late player')
 service:Loaded(p2);assert(rolls==2)
 if #result.Crates>0 then assert(not published[1] and service:Commit(result)) end
 assert(stored[1].CrateInventory.Hallow.Earned==2+entry[3] and stored[1].CrateInventory.Hallow.Paid==4)
 assert(((stored[1].CrateInventory.Lovely or {}).Earned or 0)==entry[4])
 assert(stored[1].Coins==100 and stored[1].Gems==50)
end
-- Exact percentage boundaries; losses and unsupported modes never consume RNG or write.
for _,definition in {{'Easy',.01},{'Normal',.03},{'Hard',.05}} do
 local service=new({definition[2]-1e-8,definition[2]})
 service:Complete('boundary',true,definition[1],{p1})
 assert(count(service.Current[1],'Hallow')==1 and count(service.Current[1],'Lovely')==0)
end
for _,definition in {{false,'Hard'},{false,'Easy'},{true,'Casual'},{true,'Hardcore'},{'VICTORY','Hard'}} do
 local service=new({})
 service:Complete('no-drop',definition[1],definition[2],{p1,p2})
 assert(rolls==0 and writes==0 and next(service.Pending)==nil and #published[1].Crates==0 and #published[2].Crates==0)
end
-- Empty/off-sale pools do not roll. Existing crate/skin ownership does not affect odds.
local sale=catalog.Hallow.OnSale;catalog.Hallow.OnSale=false;catalog.Lovely.OnSale=false
local service=new({});service:Complete('off-sale',true,'Hard',{p1});assert(rolls==0 and writes==0)
catalog.Hallow.OnSale=sale;catalog.Lovely.OnSale=true
service=new({0,.5});memory[1].OwnedSkins={'A','B'};service:Complete('owned',true,'Hard',{p1})
assert(rolls==2 and count(service.Current[1],'Hallow')==1)
-- No boost input is accepted; chance remains independent even with large saved bonuses.
service=new({.011,.031,.049,.051})
memory[1].RewardMultiplier=100000;memory[1].VIP=true;memory[1].CrateLuck=999
service:Complete('unboosted-easy',true,'Easy',{p1});assert(#service.Current[1].Crates==0)
service:Complete('unboosted-hard',true,'Hard',{p1});assert(count(service.Current[1],'Hallow')==1 and count(service.Current[1],'Lovely')==0)
-- Separate rolls for every player, at most one of a type per win, repeat wins stack.
service=new({0,.5,.5,0,0,0})
service:Complete('party',true,'Normal',{p1,p2});assert(count(service.Current[1],'Hallow')==1 and count(service.Current[2],'Lovely')==1)
for _,record in service.Current do assert(service:Commit(record)) end
service:Complete('next-win',true,'Hard',{p1});assert(service:Commit(service.Current[1]))
assert(stored[1].CrateInventory.Hallow.Earned==4 and stored[1].CrateInventory.Lovely.Earned==1)
-- Retry the same immutable promise, including an acknowledgement lost after commit.
service=new({0,0});local initial=Profile.Copy(memory[1]);service:Complete('retry',true,'Hard',{p1})
local record=service.Current[1];failBefore=1
assert(not service:Commit(record) and not published[1] and rolls==2)
catalog.Hallow.OnSale=false;catalog.Lovely.OnSale=false
failAfter=1;assert(not service:Commit(record) and not published[1])
local savedVersion=stored[1].CrateVersion
assert(service:Commit(record) and rolls==2 and stored[1].CrateVersion==savedVersion)
assert(stored[1].CrateInventory.Hallow.Earned==3 and stored[1].CrateInventory.Lovely.Earned==1 and #published[1].Crates==2)
assert(service:Commit(record) and rolls==2)
catalog.Hallow.OnSale=true;catalog.Lovely.OnSale=true
-- A stale game/Lobby save cannot erase the grant or restore a consumed crate.
local receiptKey=record.Key
stored[1].CrateInventory.Hallow.Earned=0;stored[1].CrateVersion+=1
local merged=Profile.MergeForSave(initial,stored[1])
assert(merged.CrateInventory.Hallow.Earned==0 and merged.QuestCrateReceipts[receiptKey])
local staleGranted=Profile.Copy(memory[1]);merged=Profile.MergeForSave(staleGranted,merged)
assert(merged.CrateInventory.Hallow.Earned==0 and merged.CrateInventory.Lovely.Earned==1)
-- Preserve concurrent currencies, paid stock and unrelated quest claims.
service=new({0,0});service:Complete('concurrent',true,'Hard',{p1})
stored[1].Coins=999;stored[1].Gems=888;stored[1].CrateInventory.Hallow.Paid=12
stored[1].QuestCrateReceipts={weekly={Kind='Weekly',Id='Week',Period=1,Crates={{Id='Hallow',Amount=1}},Grants={Coins=25}}}
assert(service:Commit(service.Current[1]))
assert(stored[1].Coins==999 and stored[1].Gems==888 and stored[1].CrateInventory.Hallow.Paid==12 and stored[1].QuestCrateReceipts.weekly)
assert(memory[1].Coins==125 and memory[1].Gems==50,'crate synchronization overwrote unsaved local match currency')
-- Zero initial data waits for load. Retry coalescing, disconnect snapshot and shutdown flush.
service=new({0,.5});memory[1]=nil;stored[1]=nil;service:Complete('late-data',true,'Easy',{p1})
record=service.Current[1];service:Retry(record);service:Retry(record);assert(#queue==1)
drain();assert(writes==0 and not record.Saved)
memory[1]=fresh();service:Loaded(p1);drain();assert(record.Saved and rolls==2 and stored[1].CrateInventory.Hallow.Earned==3)
service=new({0,0});service:Complete('leave',true,'Hard',{p1});record=service.Current[1]
failBefore=3;service:Retry(record);drain();assert(not record.Saved and #warnings==1)
memory[1]=nil;service:Removing(p1);drain();assert(record.Saved and stored[1].CrateInventory.Lovely.Earned==1)
service=new({0,0});service:Complete('shutdown',true,'Hard',{p1});failBefore=2
assert(service:Flush(wall+10) and stored[1].CrateInventory.Hallow.Earned==3 and rolls==2)
-- Unfinished previous-match promises still save, but never show in the next match's UI.
service=new({0,0});service:Complete('old',true,'Hard',{p1});record=service.Current[1]
service:Retry(record);service:Begin('new');drain()
assert(record.Saved and not published[1] and stored[1].QuestCrateReceipts['Match:old'])
-- Exercise real adapter: authoritative terminal state, participants, late load and reset.
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep);gm.CrateDefinitions='catalog';gm.CrateProfile='profile'
local world=node('Workspace','Workspace');local info=node('Folder','Info',world)
local function value(name,amount) local n=node('Value',name,info);n.Value=amount;return n end
local message=value('Message','');local running=value('GameRunning',true);value('Gamemode','Hard')
function players:GetPlayers() return {p1,p2} end
local generation=1;local json={};local serial=0
local http={GenerateGUID=function() return 'server-session' end,JSONEncode=function(_,data) serial+=1;json[tostring(serial)]=Profile.Copy(data);return tostring(serial) end}
local deps={catalog=catalog,profile=Profile,match={Capture=function() return generation end}}
env.game={ServerScriptService={Simulation={MatchService='match'}},GetService=function(_,name) return if name=='ReplicatedStorage' then rep elseif name=='Players' then players else http end}
env.workspace=world;env.require=function(id) return assert(deps[id],id) end
env.Random={new=function() return {NextNumber=function() return roll() end} end}
env.task={spawn=options.Spawn,wait=wait};env.os={clock=options.Now};env.warn=options.Warn
new({0,0,.5,0});memory[2]=nil;stored[2]=nil
local adapter=Service.Start(options.GetData,store)
assert(Service.Start(options.GetData,store)==adapter,'duplicate startup created another reward owner')
assert(rolls==0 and writes==0)
info:SetAttribute('MatchmakingRewardMultiplier',100);message.Value='VICTORY'
assert(rolls==4 and writes==0 and p1:GetAttribute('MatchCrateRewardResult')==nil)
drain();assert(writes==1 and stored[1].CrateInventory.Hallow.Earned==3)
local displayed=json[p1:GetAttribute('MatchCrateRewardResult')]
assert(displayed.MatchId=='server-session:1' and #displayed.Crates==2 and p2:GetAttribute('MatchCrateRewardResult')==nil)
message.Changed:Fire('VICTORY');assert(rolls==4 and writes==1)
memory[2]=fresh();adapter:Loaded(p2);drain()
assert(rolls==4 and stored[2].CrateInventory.Lovely.Earned==1 and json[p2:GetAttribute('MatchCrateRewardResult')].Crates[1]=='Lovely')
message.Value='';running.Value=false;generation+=1;running.Value=true
assert(p1:GetAttribute('MatchCrateRewardResult')==nil and info:GetAttribute('MatchCrateRewardMatchId')=='server-session:2')
message.Value='GAME OVER';drain();assert(rolls==4 and writes==2 and #json[p1:GetAttribute('MatchCrateRewardResult')].Crates==0)
print('Match crates passed: independent 1/3/5% rolls, sale/ownership/party rules, no losses or boosts, one per type per win, immutable/idempotent receipts, retry/disconnect/shutdown, stale/consumed stock and actual terminal-state adapter')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'match-crate-rewards.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
