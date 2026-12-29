-- Shared server-owned quest ledger. Only definitions on the server award rewards.
local Engine={}
local WEEKLY_CRATE_CHANCE=0.15
local allowed={Coins=true,Gems=true,Exp=true,Shards=true,EventCurrency=true,Pumpkins=true,CandyCanes=true}
local function stat(data,path)
 local value=data
 for key in string.gmatch(path,'[^.]+') do value=if type(value)=='table' then value[key] else nil end
 return if type(value)=='number' then value elseif value==true then 1 else 0
end
Engine.Periods=require(script.Parent.QuestClock).Periods
local function eligible(data,def)
 for _,tower in def.RequiredTowers or {} do if not table.find(data.OwnedTowers or {},tower) then return false end end
 if def.RequiredAnyTowers then
  local found=false
  for _,tower in def.RequiredAnyTowers do if table.find(data.OwnedTowers or {},tower) then found=true;break end end
  if not found then return false end
 end
 return not def.MinLevel or (data.Level or 0)>=def.MinLevel
end
local function choose(data,defs,count,id,period,salt)
 local pool={}
 for name,def in defs do if type(def)=='table' and eligible(data,def) then table.insert(pool,name) end end
 table.sort(pool)
 local seed=(math.abs(id)*48271+period*69621+salt)%2147483647
 local selected={}
 while #selected<count and #pool>0 do
  seed=(seed*16807)%2147483647
  local name=table.remove(pool,seed%#pool+1)
  table.insert(selected,{Id=name,Base=stat(data,defs[name].Progress.Stat),Claimed=false})
 end
 return selected
end
local function hasCrate(def)
 for _,reward in def.Rewards or {} do if reward=='Crate' then return true end end
 return false
end
local function assignBonus(entry,id,period,defs,crates)
 entry.BonusCrateRolled=true
 if hasCrate(defs[entry.Id]) then return end
 local pool={}
 for name,def in crates or {} do
  if type(def)=='table' and def.OnSale==true and type(def.Rewards)=='table' and #def.Rewards>0 then table.insert(pool,name) end
 end
 if #pool==0 then return end
 table.sort(pool)
 -- Independent from quest selection, stable across reconnects even before a save.
 local seed=(math.abs(id)*48271+period*69621+337)%2147483647
 for i=1,#entry.Id do seed=(seed*31+string.byte(entry.Id,i))%2147483647 end
 seed=(seed*16807)%2147483647
 if seed/2147483647>=WEEKLY_CRATE_CHANCE then return end
 seed=(seed*16807)%2147483647
 entry.BonusCrate=pool[math.floor(seed/2147483647*#pool)+1]
end
local function effectiveRewards(def,entry)
 local rewards=table.clone(def.Rewards or {})
 local inputs=table.clone(def.RewardInputs or def.RewardInput or {})
 if entry and entry.BonusCrate and not hasCrate(def) then
  table.insert(rewards,'Crate');table.insert(inputs,entry.BonusCrate)
 end
 return rewards,inputs
end
function Engine.ClaimKey(kind,name,period)
 return kind..':'..tostring(period)..':'..name
end
function Engine.Ensure(data,id,now,catalogs)
 local daily,weekly=Engine.Periods(now)
 local ledger=data.QuestLedger
 if type(ledger)~='table' then ledger={Achievements={}};data.QuestLedger=ledger end
 ledger.Achievements=ledger.Achievements or {}
 for _,name in data.CompletedStandardQuests or {} do ledger.Achievements[name]=true end
 for _,receipt in data.QuestCrateReceipts or {} do if receipt.Kind=='Achievements' then ledger.Achievements[receipt.Id]=true end end
 local changed=false
 for _,kind in {'Daily','Weekly'} do
  local period=if kind=='Daily' then daily else weekly
  if not ledger[kind] or ledger[kind].Period~=period or ledger[kind].Revision~=(catalogs[kind]._Revision or 1) then
   local entries=choose(data,catalogs[kind],if kind=='Daily' then 3 else 1,id,period,if kind=='Daily' then 11 else 97)
   if kind=='Weekly' then for _,entry in entries do assignBonus(entry,id,period,catalogs[kind],catalogs.Crates) end end
   ledger[kind]={Period=period,Revision=catalogs[kind]._Revision or 1,Entries=entries}
   changed=true
  end
  for _,entry in ledger[kind].Entries do
   if (data.QuestCrateReceipts or {})[Engine.ClaimKey(kind,entry.Id,period)] then entry.Claimed=true end
  end
 end
 return ledger,changed
end
local function rows(data,kind,ledger,defs)
 local result={}
 local function row(id,base,claimed,period,entry)
  local def=defs[id];if not def then return end
  local goal=def.Progress.Goal
  local progress=math.clamp(stat(data,def.Progress.Stat)-base,0,goal)
  local rewards,inputs=effectiveRewards(def,entry)
  table.insert(result,{Id=id,Period=period,QuestRequirement=def.QuestRequirement,Difficulty=def.Difficulty,
   Order=if type(def.Order)=='number' and def.Order==def.Order and math.abs(def.Order)~=math.huge then def.Order else nil,
   Rewards=rewards,RewardInputs=inputs,Progress=progress,Goal=goal,Claimed=claimed,Ready=progress>=goal and not claimed})
 end
 if kind=='Achievements' then
  for id in defs do row(id,0,ledger.Achievements[id]==true,0) end
 else
  for _,entry in ledger[kind].Entries do row(entry.Id,entry.Base,entry.Claimed,ledger[kind].Period,entry) end
 end
 table.sort(result,function(a,b)
  if kind=='Achievements' then
   local left,right=a.Order or math.huge,b.Order or math.huge
   if left~=right then return left<right end
  end
  return a.Id<b.Id
 end)
 return result
end
-- Summary checks avoid allocating/sorting full reward rows for a closed menu.
function Engine.HasClaimable(data,id,now,catalogs)
 local ledger=Engine.Ensure(data,id,now,catalogs)
 for _,kind in {'Daily','Weekly'} do
  for _,entry in ledger[kind].Entries do
   local def=catalogs[kind][entry.Id]
   if not entry.Claimed and def and stat(data,def.Progress.Stat)-(entry.Base or 0)>=def.Progress.Goal then return true end
  end
 end
 for name,def in catalogs.Achievements do
  if type(def)=='table' and def.Progress and not ledger.Achievements[name]
   and stat(data,def.Progress.Stat)>=def.Progress.Goal then return true end
 end
 return false
end
function Engine.Snapshot(data,id,now,catalogs)
 local ledger=Engine.Ensure(data,id,now,catalogs)
 local _,_,dailyEnd,weeklyEnd=Engine.Periods(now)
 return {Daily=rows(data,'Daily',ledger,catalogs.Daily),Weekly=rows(data,'Weekly',ledger,catalogs.Weekly),
  Achievements=rows(data,'Achievements',ledger,catalogs.Achievements),DailyEnd=dailyEnd,WeeklyEnd=weeklyEnd}
end
function Engine.Claim(data,id,now,catalogs,kind,name,period)
 if kind~='Daily' and kind~='Weekly' and kind~='Achievements' then return false,'Invalid quest type.' end
 if type(name)~='string' then return false,'Invalid quest.' end
 local ledger=Engine.Ensure(data,id,now,catalogs)
 local claimKey=Engine.ClaimKey(kind,name,period)
 if (data.QuestCrateReceipts or {})[claimKey] then return false,'Already claimed.' end
 local def=catalogs[kind][name]
 if not def then return false,'Unknown quest.' end
 local entry
 if kind=='Achievements' then
  if period~=0 then return false,'Invalid achievement.' end
  if ledger.Achievements[name] then return false,'Already claimed.' end
  entry={Base=0}
 else
  if period~=ledger[kind].Period then return false,'This quest has expired.' end
  for _,candidate in ledger[kind].Entries do if candidate.Id==name then entry=candidate;break end end
  if not entry then return false,'Quest not assigned.' end
  if entry.Claimed then return false,'Already claimed.' end
 end
 if stat(data,def.Progress.Stat)-entry.Base<def.Progress.Goal then return false,'Quest is not complete.' end
 -- Validate the entire reward list before any mutation.
 local kinds,inputs=effectiveRewards(def,entry)
 local rewards={}
 local crateGrants={}
 for index,reward in kinds do
  local value=inputs[index]
  if allowed[reward] then
   if type(value)~='number' or value~=value or value<0 or value==math.huge then return false,'Invalid reward definition.' end
  elseif reward=='Crate' then
   local crate=type(value)=='string' and catalogs.Crates and catalogs.Crates[value]
   if type(crate)~='table' then return false,'Invalid crate reward definition.' end
   table.insert(crateGrants,{Id=value,Amount=1})
  elseif reward=='Skin' or reward=='Tower' then
   if type(value)~='string' or value=='' then return false,'Invalid unlock definition.' end
  else return false,'Unsupported reward type.' end
  table.insert(rewards,{Kind=reward,Value=value})
 end
 for _,reward in rewards do
  if allowed[reward.Kind] then data[reward.Kind]=(data[reward.Kind] or 0)+reward.Value
  elseif reward.Kind~='Crate' then
   local key=if reward.Kind=='Tower' then 'OwnedTowers' else 'OwnedSkins'
   data[key]=data[key] or {};if not table.find(data[key],reward.Value) then table.insert(data[key],reward.Value) end
  end
 end
 if #crateGrants>0 then
  -- The profile saver commits earned stock exactly once from this server-owned receipt.
  -- Normal rewards are already applied in memory; the receipt also protects stale saves.
  local receipt={Kind=kind,Id=name,Period=period,Crates=crateGrants,Grants={},Skins={},Towers={}}
  for _,reward in rewards do
   if allowed[reward.Kind] then receipt.Grants[reward.Kind]=(receipt.Grants[reward.Kind] or 0)+reward.Value
   elseif reward.Kind=='Skin' then table.insert(receipt.Skins,reward.Value)
   elseif reward.Kind=='Tower' then table.insert(receipt.Towers,reward.Value) end
  end
  data.QuestCrateReceipts=data.QuestCrateReceipts or {};data.QuestCrateReceipts[claimKey]=receipt
 end
 if kind=='Achievements' then
  ledger.Achievements[name]=true
  data.CompletedStandardQuests=data.CompletedStandardQuests or {}
  if not table.find(data.CompletedStandardQuests,name) then table.insert(data.CompletedStandardQuests,name) end
 else entry.Claimed=true end
 return true
end
return Engine
