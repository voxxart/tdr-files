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
 if not records[id] then records[id]={Spent=0,Economy=0,Damage=0,OperatorDamage=0,Used={}} end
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
function Metrics.Commit(player,data,context)
 local record=get(player)
 local stats=data.QuestStats or {};data.QuestStats=stats
 local function add(key,value) stats[key]=(stats[key] or 0)+value end
 add('Spent',record.Spent);add('Damage',record.Damage);add('OperatorDamage',record.OperatorDamage)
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
 if context.Mode=='Normal' and only(Groups.Starter,false) then add('StarterNormal',1) end
 if context.Mode=='Hard' and only(Groups.Intermediate,false) then add('IntermediateHard',1) end
 if context.Mode=='Hard' and only(Groups.Splash,true) then add('SplashHard',1) end
 if (winningPlayerCount or #Players:GetPlayers())>1 then add('CoopWins',1) end
 if context.Map=='Medieval Outskirts' then add('MedievalOutskirtsWins',1) end
 if context.Map=='Outskirts' then add('OutskirtsWins',1) end
 local normalOrHard=table.find({'Normal','Hard','Insane','Chaos','Hardcore'},context.Mode)~=nil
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
 end)
 hooks[tower]=connection
end
for _,tower in towers:GetChildren() do attach(tower) end
towers.ChildAdded:Connect(attach)
towers.ChildRemoved:Connect(function(tower) local hook=hooks[tower];if hook then hook:Disconnect();hooks[tower]=nil end end)
return Metrics
