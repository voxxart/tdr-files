"""Actual shared clock/ledger: DST reset boundaries, eligibility, baselines and claims."""
from pathlib import Path
from datetime import datetime,timezone
from zoneinfo import ZoneInfo
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
modules=root/'Tower Defense R (Lobby)/ReplicatedStorage/GameModules'
clock=(modules/'QuestClock.luau').read_text()
engine=(modules/'QuestEngine.luau').read_text().replace('require(script.Parent.QuestClock)','Clock')
code='local dates={}\n'
for year in range(2025,2029):
 for month in (3,11):
  for day in range(1,15):
   for hour in (0,6,7):
    t=int(datetime(year,month,day,hour,tzinfo=timezone.utc).timestamp())
    code+=f'dates["{year}/{month}/{day}/{hour}"]={t}\n'
code+='local DateTime={fromUniversalTime=function(y,m,d,h) return {UnixTimestamp=assert(dates[y.."/"..m.."/"..d.."/"..(h or 0)])} end,fromUnixTimestamp=function(t) return {ToUniversalTime=function() return {Year=2026} end} end}\n'
code+='local Clock=(function()\n'+clock+'\nend)()\n'
ny=ZoneInfo('America/New_York')
for date in ('2026-03-07','2026-03-08','2026-11-01','2026-11-29'):
 dt=datetime.fromisoformat(date).replace(hour=19,tzinfo=ny);t=int(dt.timestamp())
 nxt=dt.replace(tzinfo=None).timestamp() if False else int((datetime.fromtimestamp(t,ny).replace(tzinfo=None)+__import__('datetime').timedelta(days=1)).replace(tzinfo=ny).timestamp())
 code+=f'do local a,w=Clock.Periods({t-1});local b,x,nextDay=Clock.Periods({t});assert(b==a+1 and nextDay=={nxt});end\n'
t=int(datetime(2026,11,29,19,tzinfo=ny).timestamp())
code+=f'do local _,a=Clock.Periods({t-1});local _,b=Clock.Periods({t});assert(b==a+1) end\n'
code+='local Engine=(function()\n'+engine+'\nend)()\n'
code+=r'''
local function quest(stat,goal) return {QuestRequirement='Test',Difficulty='Easy',Progress={Stat=stat,Goal=goal},Rewards={'Coins','Gems'},RewardInputs={300,50}} end
local catalogs={Daily={A=quest('Wins',2),B=quest('Kills',10),C=quest('Playtime',5),D=quest('Wins',1),Locked=quest('Wins',1)},Weekly={Week=quest('Wins',3)},Achievements={Legacy=quest('Level',10),Fresh=quest('Kills',100)}}
catalogs.Daily.Locked.RequiredTowers={'Operator'}
local now=1795996800
local data={OwnedTowers={'Trooper'},Wins=10,Kills=100,Playtime=60,Level=10,CompletedStandardQuests={'Legacy'},Coins=0,Gems=0}
local snapshot=Engine.Snapshot(data,1,now,catalogs)
assert(#snapshot.Daily==3 and #snapshot.Weekly==1)
for _,row in snapshot.Daily do assert(row.Id~='Locked' and row.Progress==0) end
assert(data.QuestLedger.Achievements.Legacy)
assert(not Engine.Claim(data,1,now,catalogs,'Achievements','Legacy',0),'legacy claims must not duplicate')
local row=snapshot.Daily[1]
assert(not Engine.Claim(data,1,now,catalogs,'Daily',row.Id,row.Period))
data.Wins+=3;data.Kills+=20;data.Playtime+=5
assert(Engine.Claim(data,1,now,catalogs,'Daily',row.Id,row.Period))
assert(data.Coins==300 and data.Gems==50)
assert(not Engine.Claim(data,1,now,catalogs,'Daily',row.Id,row.Period))
assert(not Engine.Claim(data,1,now,catalogs,'Daily','Locked',row.Period))
assert(not Engine.Claim(data,1,now+86400,catalogs,'Daily',row.Id,row.Period),'stale period must never claim replacement')
assert(Engine.Claim(data,1,now+86400,catalogs,'Achievements','Fresh',0))
assert(table.find(data.CompletedStandardQuests,'Fresh'))
local before=data.Coins
catalogs.Achievements.Bad=quest('Wins',1);catalogs.Achievements.Bad.Rewards={'Coins','Gems'};catalogs.Achievements.Bad.RewardInputs={100,-5}
assert(not Engine.Claim(data,1,now+86400,catalogs,'Achievements','Bad',0) and data.Coins==before,'partial grant on invalid reward')
local original=data.QuestLedger.Daily.Entries
Engine.Ensure(data,1,now+86400,catalogs)
assert(original==data.QuestLedger.Daily.Entries,'reopening must not reroll')
local first=Engine.Snapshot({OwnedTowers={'Trooper'}},99,now,catalogs)
local second=Engine.Snapshot({OwnedTowers={'Trooper'}},99,now,catalogs)
for i,v in first.Daily do assert(v.Id==second.Daily[i].Id,'stable personal selection') end
catalogs.Achievements.Fresh.Order=50;catalogs.Achievements.Legacy.Order=10
local sorted=Engine.Snapshot(data,1,now+86400,catalogs).Achievements
assert(sorted[1].Id=='Legacy' and sorted[2].Id=='Fresh' and sorted[3].Id=='Bad','custom order or missing-order fallback')
catalogs.Achievements.Fresh.Order=10
sorted=Engine.Snapshot(data,1,now+86400,catalogs).Achievements
assert(sorted[1].Id=='Fresh' and sorted[2].Id=='Legacy','same order must use stable ID tie-break')
print('Quest engine: DST daily/Sunday resets, eligibility, unique deterministic picks, incremental progress, migration, replay/stale claims, atomic rewards passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
