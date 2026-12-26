"""Real quest assignment/claim, profile merges and live claim-service retry behavior."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R (Lobby)'
paths={'engine':base/'ReplicatedStorage/GameModules/QuestEngine.luau','profile':base/'ReplicatedStorage/GameModules/CrateProfile.luau','service':base/'ServerScriptService/QuestSystem/Service.luau','fixture':root/'tests/fixtures/settings-engine.luau'}
for name in ['QuestEngine.luau','CrateProfile.luau','CrateDefinitions.luau']:
 assert (base/'ReplicatedStorage/GameModules'/name).read_bytes()==(root/'Tower Defense R/ReplicatedStorage/GameModules'/name).read_bytes()
code='local sources={}\n'+''.join(f'sources.{key}=[====[{path.read_text()}]====]\n' for key,path in paths.items())
code+=r'''
local Profile=assert(loadstring(sources.profile))()
local Clock={Periods=function(now) return math.floor(now/86400),math.floor(now/604800),(math.floor(now/86400)+1)*86400,(math.floor(now/604800)+1)*604800 end}
local module=assert(loadstring(sources.engine));setfenv(module,setmetatable({script={Parent={QuestClock='clock'}},require=function(id) assert(id=='clock');return Clock end},{__index=getfenv()}))
local Engine=module()
local now=1234567890
local function quest(rewards,inputs) return {QuestRequirement='Win 3',Difficulty='Hard',Progress={Stat='Wins',Goal=3},Rewards=rewards or {'Coins','Gems'},RewardInputs=inputs or {100,10}} end
local crates={Hallow={OnSale=true,Rewards={{Skin='One'}}},Deluxe={OnSale=false,Rewards={{Skin='Two'}}},Third={OnSale=true,Rewards={{Skin='Three'}}}}
local catalogs={Daily={One=quest(),Two=quest(),Three=quest()},Weekly={Week=quest()},Achievements={Achieve=quest()},Crates=crates}
local function fresh() return {Coins=10,Gems=0,Wins=0,OwnedTowers={},OwnedSkins={}} end
local winners,types,user,loser=0,{},nil,nil
for id=1,10000 do
 local d=fresh();local ledger=Engine.Ensure(d,id,now,catalogs);local entry=ledger.Weekly.Entries[1]
 assert(entry.BonusCrateRolled,'new weekly was not evaluated')
 for _,daily in ledger.Daily.Entries do assert(not daily.BonusCrate and not daily.BonusCrateRolled,'daily got a weekly roll') end
 if entry.BonusCrate then
  winners+=1;types[entry.BonusCrate]=(types[entry.BonusCrate] or 0)+1
  assert(entry.BonusCrate~='Deluxe','off-sale crate entered the bonus pool');user=user or id
 else loser=loser or id end
end
assert(winners>1300 and winners<1700,'15% rate is outside the expected range')
assert(types.Hallow>500 and types.Third>500,'crate choice did not use the whole on-sale pool')
local data=fresh();local ledger=Engine.Ensure(data,user,now,catalogs);local entry=ledger.Weekly.Entries[1]
local bonus=entry.BonusCrate;local period=ledger.Weekly.Period
local original=Profile.Copy(data)
for _=1,20 do Engine.Ensure(data,user,now+100,catalogs);assert(data.QuestLedger.Weekly.Entries[1]==entry and entry.BonusCrate==bonus) end
local reconnect=Profile.Copy(original);Engine.Ensure(reconnect,user,now,catalogs);assert(reconnect.QuestLedger.Weekly.Entries[1].BonusCrate==bonus)
local unsaved=fresh();Engine.Ensure(unsaved,user,now,catalogs);assert(unsaved.QuestLedger.Weekly.Entries[1].BonusCrate==bonus,'reconnect before first save rerolled the reward')
local snapshot=Engine.Snapshot(data,user,now,catalogs)
assert(#snapshot.Weekly[1].Rewards==3 and snapshot.Weekly[1].Rewards[3]=='Crate' and snapshot.Weekly[1].RewardInputs[3]==bonus)
assert(#catalogs.Weekly.Week.Rewards==2,'personal bonus mutated the shared quest definition')
local noBonus=fresh();Engine.Ensure(noBonus,loser,now,catalogs)
for _=1,10 do Engine.Ensure(noBonus,loser,now,catalogs);assert(not noBonus.QuestLedger.Weekly.Entries[1].BonusCrate) end
-- Existing assignments get no retroactive roll, and changing sales cannot change a promise.
local legacy=Profile.Copy(original);legacy.QuestLedger.Weekly.Entries[1].BonusCrate=nil;legacy.QuestLedger.Weekly.Entries[1].BonusCrateRolled=nil
Engine.Ensure(legacy,user,now,catalogs);assert(not legacy.QuestLedger.Weekly.Entries[1].BonusCrateRolled)
crates.Hallow.OnSale=false;crates.Third.OnSale=false
Engine.Ensure(data,user,now,catalogs);assert(entry.BonusCrate==bonus)
local noPool=fresh();Engine.Ensure(noPool,user,now,catalogs);assert(not noPool.QuestLedger.Weekly.Entries[1].BonusCrate)
crates.Hallow.OnSale=true;crates.Third.OnSale=true
Engine.Ensure(noPool,user,now,catalogs);assert(not noPool.QuestLedger.Weekly.Entries[1].BonusCrate,'later sale change rerolled an existing assignment')
-- Earned grant and normal rewards persist together, once, through callback retries.
data.Wins=3;assert(Engine.Claim(data,user,now,catalogs,'Weekly','Week',period))
assert(data.Coins==110 and data.Gems==10 and data.QuestCrateReceipts and not data.CrateInventory)
local stored=Profile.MergeForSave(data,original)
assert(stored.CrateInventory[bonus].Earned==1 and stored.CrateInventory[bonus].Paid==0)
local repeated=Profile.MergeForSave(data,original) -- Retried UpdateAsync callback.
assert(repeated.CrateInventory[bonus].Earned==1)
Profile.Sync(data,stored)
assert(data.CrateInventory[bonus].Earned==1 and data.Coins==110)
assert(not Engine.Claim(data,user,now,catalogs,'Weekly','Week',period))
local version=stored.CrateVersion
stored=Profile.MergeForSave(data,stored);assert(stored.CrateInventory[bonus].Earned==1 and stored.CrateVersion==version)
local staleClaim=Profile.Copy(original);staleClaim.Wins=3
assert(Engine.Claim(staleClaim,user,now,catalogs,'Weekly','Week',period))
stored=Profile.MergeForSave(staleClaim,stored)
assert(stored.CrateInventory[bonus].Earned==1 and stored.Coins==110,'two stale servers duplicated the weekly grant')
-- Latest canonical stock wins, including unrelated grants and consumed quest crates.
stored.CrateInventory[bonus].Earned=0;stored.CrateVersion+=1
local oldGame=Profile.Copy(original);oldGame.Coins+=20
local gameSave=Profile.MergeForSave(oldGame,stored)
assert(gameSave.CrateInventory[bonus].Earned==0 and gameSave.Coins==130 and gameSave.Gems==10)
assert(gameSave.QuestLedger.Weekly.Entries[1].Claimed,'stale game save erased the claim marker')
Profile.Sync(oldGame,gameSave);Profile.Sync(oldGame,gameSave);assert(oldGame.Coins==130 and oldGame.CrateInventory[bonus].Earned==0)
assert(not Engine.Claim(oldGame,user,now,catalogs,'Weekly','Week',period))
local concurrent=Profile.Copy(original);concurrent.CrateInventory={[bonus]={Earned=5,Paid=2}};concurrent.CrateVersion=7
local merged=Profile.MergeForSave(data,concurrent)
assert(merged.CrateInventory[bonus].Earned==6 and merged.CrateInventory[bonus].Paid==2,'claim overwrote other stock')
-- Definitions already rewarding a crate skip the 15% extra; off-sale rewards remain claimable.
local explicit={Daily=catalogs.Daily,Weekly={Fixed=quest({'Coins','Crate'},{25,'Deluxe'})},Achievements={},Crates=crates}
local fixed=fresh();Engine.Ensure(fixed,user,now,explicit)
assert(not fixed.QuestLedger.Weekly.Entries[1].BonusCrate)
fixed.Wins=3;assert(Engine.Claim(fixed,user,now,explicit,'Weekly','Fixed',fixed.QuestLedger.Weekly.Period))
local fixedStored=Profile.MergeForSave(fixed,nil)
assert(fixedStored.CrateInventory.Deluxe.Earned==1 and fixedStored.Coins==35)
-- Invalid reward definitions cannot partially pay normal rewards.
local bad=fresh();Engine.Ensure(bad,user,now,explicit);bad.Wins=3
explicit.Weekly.Fixed.RewardInputs[2]='Missing'
assert(not Engine.Claim(bad,user,now,explicit,'Weekly','Fixed',bad.QuestLedger.Weekly.Period) and bad.Coins==10 and not bad.QuestCrateReceipts)
-- Weekly rollover evaluates a new assignment; old claims cannot target it.
local previousEntry=data.QuestLedger.Weekly.Entries[1]
Engine.Ensure(data,user,now+604800,catalogs)
assert(data.QuestLedger.Weekly.Entries[1]~=previousEntry and data.QuestLedger.Weekly.Entries[1].BonusCrateRolled)
assert(not Engine.Claim(data,user,now+604800,catalogs,'Weekly','Week',period))
-- Run the real Lobby claim service, including save-failure retry UI and duplicate claims.
local fixture=assert(loadstring(sources.fixture))();local node=fixture.Node
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep)
for name,key in {QuestEngine='engine',DailyQuests='daily',WeeklyQuests='weekly',AchievementData='achievements',CrateDefinitions='crates'} do gm[name]=key end
local players=node('Folder','Players');players.PlayerRemoving=fixture.Signal()
local player=node('Player','Tester',players);player.UserId=user
local refresh=node('RemoteEvent','Refresh',rep);function refresh:FireClient() end
local memory=fresh();local database
Engine.Ensure(memory,user,now,catalogs);memory.Wins=3
local fail=true;local saves=0
local function save()
 saves+=1;if fail then return false end
 database=Profile.MergeForSave(memory,database)
 Profile.Sync(memory,database);return true
end
local ticks=0
local deps={engine=Engine,daily=catalogs.Daily,weekly=catalogs.Weekly,achievements=catalogs.Achievements,crates=crates}
local tasks={wait=function() coroutine.yield() end,spawn=function(fn) local co=coroutine.create(fn);local ok,e=coroutine.resume(co);assert(ok,e);return co end}
local serviceEnv=setmetatable({game={GetService=function(_,name) return if name=='Players' then players else rep end},
 require=function(key) return assert(deps[key],key) end,Instance={new=function(class) return node(class,class) end},
 os={time=function() return now end,clock=function() return ticks end},task=tasks},{__index=getfenv()})
local serviceModule=assert(loadstring(sources.service));setfenv(serviceModule,serviceEnv);serviceModule().Start(function() return memory end,save)
local request=rep.QuestRequest
local function rpc(action,kind,id,p) ticks+=1;return request.OnServerInvoke(player,action,kind,id,p) end
local current=rpc('Snapshot').State.Weekly[1]
local pending=rpc('Claim','Weekly',current.Id,current.Period)
assert(not pending.Success and pending.State.Weekly[1].Pending and pending.State.Weekly[1].Ready and not pending.State.Weekly[1].Claimed,'failed save disabled the retry button')
assert(memory.Coins==110 and not database)
fail=false
local confirmed=rpc('Claim','Weekly',current.Id,current.Period)
assert(confirmed.Success and confirmed.State.Weekly[1].Claimed and not confirmed.State.Weekly[1].Ready)
assert(database.CrateInventory[bonus].Earned==1 and memory.CrateInventory[bonus].Earned==1 and memory.Coins==110)
assert(not rpc('Claim','Weekly',current.Id,current.Period).Success and database.CrateInventory[bonus].Earned==1)
print('Weekly crate bonuses passed: 15% assignment-only selection, sale filtering, saved/no-bonus stability, explicit crate rewards, atomic/idempotent grants, stale/consumed stock, rollover and live claim save retries')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'weekly-crate-bonus.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
