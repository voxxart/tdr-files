local Rep=game:GetService('ReplicatedStorage')
local Players=game:GetService('Players')
local Modules=Rep:WaitForChild('GameModules')
local Engine=require(Modules.QuestEngine)
local catalogs={Daily=require(Modules.DailyQuests),Weekly=require(Modules.WeeklyQuests),Achievements=require(Modules.AchievementData),Crates=require(Modules.CrateDefinitions)}
local Service={}
function Service.Start(getData,saveData)
 local function remote(name,class)
  local object=Rep:FindFirstChild(name)
  if not object then object=Instance.new(class);object.Name=name;object.Parent=Rep end
  assert(object:IsA(class));return object
 end
 local request=remote('QuestRequest','RemoteFunction')
 local changed=remote('QuestState','RemoteEvent')
 local clients,busy,last,pending={},{},{},{}
 local function snapshot(player)
  local data=getData(player)
  if not data then return nil end
  local state=Engine.Snapshot(data,player.UserId,os.time(),catalogs)
  local previous=pending[player]
  if previous then
   for _,row in state[previous.Kind] or {} do
    if row.Id==previous.Id and row.Period==previous.Period then row.Pending=true;row.Ready=true;row.Claimed=false end
   end
  end
  return state
 end
 local function publish(player)
  local data=getData(player)
  for _,key in {'Coins','Gems','Exp','Shards','EventCurrency','CandyCanes'} do
   if type(data[key])=='number' then player:SetAttribute(key,data[key]) end
  end
  local refresh=Rep:FindFirstChild('Refresh');if refresh then refresh:FireClient(player) end
 end
 local function claim(player,kind,id,period)
  local data=getData(player)
  if not data then return {Error='Player data is still loading.'} end
  if busy[player] then return {Error='Please wait.'} end
  busy[player]=true
  local ok,result=pcall(function()
   local success,message
   local previous=pending[player]
   if previous then
    if saveData(player)~=true then return {Error='Save pending. Please retry.',State=snapshot(player)} end
    pending[player]=nil
    if previous.Kind==kind and previous.Id==id and previous.Period==period then
     publish(player);return {Success=true,State=snapshot(player)}
    end
   end
   success,message=Engine.Claim(data,player.UserId,os.time(),catalogs,kind,id,period)
   if success then
    pending[player]={Kind=kind,Id=id,Period=period}
    local saved=saveData(player)
    if saved==true then pending[player]=nil end
    publish(player)
    return {Success=saved==true,Error=if saved==true then nil else 'Save pending. Please retry.',State=snapshot(player)}
   end
   return {Error=message,State=snapshot(player)}
  end)
  busy[player]=nil
  if not ok then warn('Quest claim failed: '..tostring(result));return {Error='Unable to claim. Please retry.'} end
  return result
 end
 request.OnServerInvoke=function(player,action,kind,id,period)
  local now=os.clock()
  if last[player] and now-last[player]<0.25 then return {Error='Please wait.'} end
  last[player]=now
  if action=='Close' then clients[player]=nil;return {} end
  if action=='Snapshot' then clients[player]=true;return {State=snapshot(player)} end
  if action=='Claim' then return claim(player,kind,id,period) end
  return {Error='Invalid quest request.'}
 end
 -- Retired clients can only claim the matching server-defined achievement.
 local legacy=Rep:FindFirstChild('AwardStandardQuest')
 if legacy then legacy.OnServerInvoke=function(player,id) return claim(player,'Achievements',id,0).Success==true end end
 Players.PlayerRemoving:Connect(function(player) clients[player]=nil;busy[player]=nil;last[player]=nil;pending[player]=nil end)
 task.spawn(function()
  while true do
   task.wait(5)
   for player in clients do if player.Parent then local state=snapshot(player);if state then changed:FireClient(player,state) end else clients[player]=nil end end
  end
 end)
end
return Service
