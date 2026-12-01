"""Run authoritative quest metrics against actual tower signal deltas and match outcomes."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/ServerScriptService/Simulation/QuestMetrics.luau').read_text()
s=s.replace('local Groups=require(Rep.GameModules.QuestTowerGroups)',"local Groups={Starter={'Trooper'},Intermediate={'Operator'},Splash={'Demolitionist','Mortar'},Eco={'Mob Farm'},Support={'Commander','Medic','Mob Farm'}}")
code=r'''
local function signal()
 local s={Listeners={}}
 function s:Connect(fn) local c={Live=true};function c:Disconnect() self.Live=false end;self.Listeners[c]=fn;return c end
 function s:Fire(...) for c,fn in self.Listeners do if c.Live then fn(...) end end end
 return s
end
local p1={UserId=1,Name='First'};local p2={UserId=2,Name='Second'}
local roster={p1,p2}
local players={GetPlayers=function() return roster end,FindFirstChild=function(_,name) return if name=='First' then p1 else p2 end}
local towers={ChildAdded=signal(),ChildRemoved=signal(),GetChildren=function() return {} end}
local workspace={WaitForChild=function() return towers end}
local game={GetService=function(_,name) return if name=='Players' then players else {} end}
local Metrics=(function()
'''+s+r'''
end)()
local function tower(name,player,initialDamage)
 local damage={Value=initialDamage or 0,Changed=signal()}
 function damage:GetAttribute(key) return self[key] end
 function damage:GetPropertyChangedSignal() return self.Changed end
 local config={FindFirstChild=function(_,key) return if key=='TotalDamage' then damage elseif key=='Owner' then {Value=player.Name} else nil end}
 local model={Name=name,IsA=function() return true end,GetAttribute=function() return nil end,FindFirstChild=function(_,key) return if key=='Config' then config else nil end}
 towers.ChildAdded:Fire(model)
 return model,damage
end
Metrics.Spend(p1,100) -- Pre-wave purchases survive first Begin.
Metrics.Begin(1,function(p) return {SelectedTowers=if p==p1 then {'Demolitionist'} else {'Operator'}} end)
local model,damage=tower('Trooper',p1)
damage.Value=1000;damage.Changed:Fire()
damage.Value=1500;damage.Changed:Fire()
towers.ChildRemoved:Fire(model)
damage.Value=9999;damage.Changed:Fire() -- Sold towers no longer have live subscriptions.
local op,d=tower('Operator',p2,5000) -- Upgraded clone's inherited total is not new damage.
d.Value=255000;d.Changed:Fire()
Metrics.Spend(p1,99900);Metrics.Economy(p1,125000)
Metrics.Finish();roster={p1} -- Another player can leave after victory before claiming rewards.
local data={}
Metrics.Commit(p1,data,{Win=true,Mode='Normal',Map='Medieval Outskirts',HardMap=true,ReducedPlacement=true,AnyModifier=true})
assert(data.QuestStats.Spent==100000 and data.QuestStats.Spend100kMatches==1 and data.QuestStats.Economy125kMatches==1)
assert(data.QuestStats.Damage==1500 and data.QuestStats.StarterNormal==1 and data.QuestStats.CoopWins==1)
assert(data.QuestStats.MedievalOutskirtsWins==1 and not data.QuestStats.OutskirtsWins)
assert(data.QuestStats.HardMapWins==1 and data.QuestStats.ReducedPlacementWins==1 and data.QuestStats.ModifierWins==1)
local second={}
Metrics.Commit(p2,second,{Win=true,Mode='Hard',Map='Outskirts'})
assert(second.QuestStats.OperatorDamage==250000 and second.QuestStats.IntermediateHard==1 and second.QuestStats.OutskirtsWins==1)
Metrics.Begin(2,function() return {SelectedTowers={'Mortar','Trooper'}} end)
tower('Mortar',p1)
local bad={}
Metrics.Commit(p1,bad,{Win=true,Mode='Hard',Map='Outskirts'})
assert(not bad.QuestStats.SplashHard and bad.QuestStats.Spent==0,'mixed loadout or stale previous-match metrics')
Metrics.Begin(3,function() return {SelectedTowers={'Mortar'}} end)
local valid={};Metrics.Commit(p1,valid,{Win=true,Mode='Hard',Map='Outskirts'})
assert(valid.QuestStats.SplashHard==1)
Metrics.Begin(4,function() return {SelectedTowers={'Trooper'}} end)
tower('Trooper',p1)
Metrics.Add(p1,'Placements',150);Metrics.Add(p1,'Abilities',45);Metrics.Add(p1,'Healing',25000)
local enemy={FindFirstChild=function(_,name) return if name=='IsBoss' then {} else nil end}
Metrics.Unique(p1,enemy,'Stuns');Metrics.Unique(p1,enemy,'Stuns')
Metrics.Unique(p1,enemy,'Ignites');Metrics.Unique(p1,enemy,'Ignites')
Metrics.Hit(p1,enemy,123,'Burn');Metrics.UnitHit('First',enemy,100,false)
local extended={}
Metrics.Commit(p1,extended,{Win=true,Mode='Normal',Map='Coast Line',MapDifficulty='Nightmare',BaseHealth=1})
assert(extended.QuestStats.Placements==150 and extended.QuestStats.Abilities==45 and extended.QuestStats.Healing==25000)
assert(extended.QuestStats.Stuns==1 and extended.QuestStats.Ignites==1)
assert(extended.QuestStats.BossDamage==223 and extended.QuestStats.BossFireDamage==123)
assert(extended.QuestStats.UnitDamage==100 and extended.QuestStats.Damage==100)
assert(extended.QuestStats.NormalOneHP==1 and extended.QuestStats.NightmareMap==1)
local accumulated={}
for match=5,7 do
 Metrics.Begin(match,function() return {SelectedTowers={'Operator'}} end)
 tower('Operator',p1)
 Metrics.Commit(p1,accumulated,{Win=true,Mode='Hard',Map='Baseplate',LastLife=true})
end
assert(accumulated.QuestStats.IntermediateHard==3 and accumulated.QuestStats.BaseplateHard==3 and accumulated.QuestStats.BaseplateLastLife==3)
print('Quest match metrics: spend/income thresholds, actual damage, inherited totals, sold cleanup, category/loadout wins, map separation, co-op snapshot and match reset passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
