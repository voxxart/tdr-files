from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
paths={'groups':'Tower Defense R/ReplicatedStorage/GameModules/QuestTowerGroups.luau','daily':'Tower Defense R/ReplicatedStorage/GameModules/DailyQuests.luau','weekly':'Tower Defense R/ReplicatedStorage/GameModules/WeeklyQuests.luau','shop':'Tower Defense R (Lobby)/ReplicatedStorage/TowerShop.luau'}
code='local sources={}\n'+'\n'.join('sources.'+key+'=[====['+(root/path).read_text()+']====]' for key,path in paths.items())+r"""
local loaded={}
local function load(key)
 if loaded[key] then return loaded[key] end
 local fn=assert(loadstring(sources[key]))
 setfenv(fn,setmetatable({script={Parent={QuestTowerGroups='groups'}},require=load},{__index=getfenv()}))
 loaded[key]=fn();return loaded[key]
end
local Daily,Weekly,Shop,Groups=load('daily'),load('weekly'),load('shop'),load('groups')
assert(table.find(Groups.Eco,"Outlaw") and table.find(Groups.Eco,"Golden Outlaw") and table.find(Groups.Eco,"Mob Farm"))
assert(table.find(Groups.Splash,"Mine Layer"))
assert(table.find(Daily.Heal25000.RequiredAnyTowers,"Medic") and table.find(Daily.Heal25000.RequiredAnyTowers,"Tree"))
local count=0
for id,def in Daily do if type(def)=='table' then count+=1;assert((def.Progress.Stat:match('^QuestStats%.') or def.Progress.Stat=='Wins') and #def.Rewards==#def.RewardInputs,id) end end
assert(count==33)
count=0;for _,def in Weekly do if type(def)=='table' then count+=1 end end;assert(count==15)
assert(Daily.OperatorDamage.RequiredTowers[1]=='Operator' and Daily.OperatorDamage.Progress.Goal==250000)
assert(Weekly.WeeklySpend.Progress.Goal==40000000 and Weekly.WeeklyDamage.Progress.Goal==25000000)
assert(Weekly.IntermediateHard.Progress.Goal==3)
assert(Weekly.IntermediateHard.RewardInputs[1]==5000 and Weekly.IntermediateHard.RewardInputs[2]==500)
for _,category in {'Starter','Intermediate'} do
 for name,def in Shop do if def.ShopLayout==category then assert(table.find(Groups[category],name),name) end end
 for _,name in Groups[category] do assert(Shop[name].ShopLayout==category,name) end
end
print('Quest catalogs: all 33 daily/15 weekly, requested thresholds, rewards, Operator gating and TowerShop categories passed')
"""
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
