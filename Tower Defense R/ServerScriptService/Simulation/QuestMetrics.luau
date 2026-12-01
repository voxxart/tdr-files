-- Authoritative match metrics; signals collect damage, explicit commits collect purchases/income.
local Rep=game:GetService('ReplicatedStorage')
local Players=game:GetService('Players')
local Groups=require(Rep.GameModules.QuestTowerGroups)
local Metrics={}
local records={}
local generation
local winningPlayerCount
local function get(player)
 local id=if type(player)=='number' then player else player.UserId
 if not records[id] then records[id]={Spent=0,Economy=0,Damage=0,OperatorDamage=0,Used={},Counters={},Seen={}} end
 return records[id]
end
function Metrics.Begin(nextGeneration,getData)
 if generation and generation~=nextGeneration then table.clear(records) end
 generation=nextGeneration
 winningPlayerCount=nil
 for _,player in Players:GetPlayers() do
  local record=get(player)
  local data=getData(player)
  record.Equipped=table.clone(data and data.SelectedTowers or {})
 end
end
function Metrics.Finish() winningPlayerCount=#Players:GetPlayers() end
function Metrics.Spend(player,amount)
 if player and amount>0 then get(player).Spent+=amount end
end
function Metrics.Economy(player,amount)
 if player and amount>0 then get(player).Economy+=amount end
end
local function owner(source)
 if type(source)=='string' then return Players:FindFirstChild(source) end
 if source and ((typeof(source)=='Instance' and source:IsA('Player')) or (type(source)=='table' and source.UserId)) then return source end
 local value=source and source:FindFirstChild('Owner')
 return value and Players:FindFirstChild(value.Value)
end
function Metrics.Add(source,key,amount)
 local player=owner(source)
 if player and type(amount)=='number' and amount>0 then
  local counters=get(player).Counters;counters[key]=(counters[key] or 0)+amount
 end
end
function Metrics.Unique(source,target,key)
 local player=owner(source);if not player or not target then return end
 local record=get(player)
 local seen=record.Seen[key]
 if not seen then seen=setmetatable({}, {__mode='k'});record.Seen[key]=seen end
 if not seen[target] then seen[target]=true;Metrics.Add(player,key,1) end
end
function Metrics.Hit(source,target,actual,kind)
 if not target or actual<=0 then return end
 if target:FindFirstChild('IsBoss') or target:FindFirstChild('IsFinalBoss') then
  Metrics.Add(source,'BossDamage',actual)
  if kind=='Burn' or kind=='Fire' then Metrics.Add(source,'BossFireDamage',actual) end
  if typeof(source)=='Instance' and source.Parent then
   local name=source.Parent:GetAttribute('TowerName') or source.Parent.Name
   if name=='Railgunner' then Metrics.Add(source,'RailgunnerBossDamage',actual) end
  end
 end
end
function Metrics.UnitHit(source,target,amount,linked,kind)
 Metrics.Add(source,'UnitDamage',amount)
 if not linked then Metrics.Add(source,'Damage',amount) end
 if target then Metrics.Hit(source,target,amount,kind) end
end
function Metrics.Commit(player,data,context)
 local record=get(player)
 local stats=data.QuestStats or {};data.QuestStats=stats
 local function add(key,value) stats[key]=(stats[key] or 0)+value end
 add('Spent',record.Spent);add('Damage',record.Damage);add('OperatorDamage',record.OperatorDamage)
 add('Economy',record.Economy)
 for key,value in record.Counters do add(key,value) end
 if record.Spent>=100000 then add('Spend100kMatches',1) end
 if record.Economy>=125000 then add('Economy125kMatches',1) end
 if not context.Win then return end
 local function only(group,equipped)
  local names=if equipped then record.Equipped or {} else record.Used
  local count=0
  if equipped then
   for _,name in names do count+=1;if not table.find(group,name) then return false end end
  else
   for name in names do count+=1;if not table.find(group,name) then return false end end
  end
  return count>0
 end
 local function without(group)
  local equipped=record.Equipped or {}
  if #equipped==0 then return false end
  for _,name in equipped do if table.find(group,name) then return false end end
  for name in record.Used do if table.find(group,name) then return false end end
  return true
 end
 if context.HardMap then add('HardMapAny',1) end
 if context.MapDifficulty=='Insane' then add('InsaneMap',1) end
 if context.MapDifficulty=='Nightmare' then add('NightmareMap',1) end
 if context.Mode=='Hard' then
  if record.Used.Railgunner then add('RailgunnerHard',1) end
  if without(Groups.Eco) then add('NoEcoHard',1) end
  if without(Groups.Support) then add('NoSupportHard',1) end
  if context.Map=='Baseplate' then
   add('BaseplateHard',1)
   if context.LastLife then add('BaseplateLastLife',1) end
  end
  if context.Map=='Outskirts' and without(Groups.Eco) and without(Groups.Support) then add('OutskirtsRestricted',1) end
 end
 if context.Mode=='Normal' then
  if context.LastLife then add('LastLifeNormal',1) end
  if context.BaseHealth==1 and not context.AnyModifier then add('NormalOneHP',1) end
 end
 if context.Mode=='Easy' then
  if context.DeathWish then add('EasyDeathWish',1) end
  if context.Map=='Retro Path' then add('RetroEasy',1) end
  if context.Map=='Coast Line' and context.LastLife then add('CoastLastLife',1) end
 end
 if context.Mode=='Normal' and only(Groups.Starter,false) then add('StarterNormal',1) end
 if context.Mode=='Hard' and only(Groups.Intermediate,false) then add('IntermediateHard',1) end
 if context.Mode=='Hard' and only(Groups.Splash,true) then add('SplashHard',1) end
 if (winningPlayerCount or #Players:GetPlayers())>1 then add('CoopWins',1) end
 if context.Map=='Medieval Outskirts' then add('MedievalOutskirtsWins',1) end
 if context.Map=='Outskirts' then add('OutskirtsWins',1) end
 local normalOrHard=table.find({'Normal','Hard','Insane','Chaos','Hardcore'},context.Mode)~=nil
 if normalOrHard and only(Groups.Eco,false) then add('EcoOnly',1) end
 if normalOrHard and context.BuffedEnemies then add('BuffedEnemiesWins',1) end
 if context.HardMap and normalOrHard then add('HardMapWins',1) end
 if context.ReducedPlacement and normalOrHard then add('ReducedPlacementWins',1) end
 if context.AnyModifier then add('ModifierWins',1) end
end
local towers=workspace:WaitForChild('Towers')
local hooks={}
local function attach(tower)
 if hooks[tower] or not tower:IsA('Model') then return end
 local config=tower:FindFirstChild('Config')
 local owner=config and config:FindFirstChild('Owner')
 local damage=config and config:FindFirstChild('TotalDamage')
 if not owner or not damage then return end
 local player=Players:FindFirstChild(owner.Value)
 if not player then return end
 local name=tower:GetAttribute('TowerName') or tower.Name
 get(player).Used[name]=true
 local previous=damage.Value
 local connection=damage:GetPropertyChangedSignal('Value'):Connect(function()
  local current=damage.Value
  local delta=math.max(0,current-previous);previous=current
  local record=get(player);record.Damage+=delta
  if name=='Operator' then record.OperatorDamage+=delta end
  if name=='Heavy' then Metrics.Add(player,'HeavyDamage',delta) end
  if name=='Mine Layer' then Metrics.Add(player,'MineDamage',delta) end
 end)
 hooks[tower]=connection
end
for _,tower in towers:GetChildren() do attach(tower) end
towers.ChildAdded:Connect(attach)
towers.ChildRemoved:Connect(function(tower) local hook=hooks[tower];if hook then hook:Disconnect();hooks[tower]=nil end end)
return Metrics
