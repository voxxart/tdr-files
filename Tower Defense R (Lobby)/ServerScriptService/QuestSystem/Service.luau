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
 local clients,watchers,lastReady,lastWatch,busy,last,pending={},{},{},{},{},{},{}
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
 local function claimable(player)
  local data=getData(player)
  if not data then return false end
  return pending[player]~=nil or Engine.HasClaimable(data,player.UserId,os.time(),catalogs)
 end
 local function stateReady(state)
  for _,kind in {'Daily','Weekly','Achievements'} do
   for _,row in state[kind] or {} do if row.Ready and not row.Claimed then return true end end
  end
  return false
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
  -- Passive registration/cleanup is cheap and must not consume the claim rate limit.
  if action=='Close' then clients[player]=nil;return {} end
  if action=='Unwatch' then clients[player]=nil;watchers[player]=nil;return {} end
  if action=='Watch' then
   if not watchers[player] then
    watchers[player]=true
    local now=os.clock()
    if not lastWatch[player] or now-lastWatch[player]>=0.25 then lastWatch[player]=now;lastReady[player]=claimable(player) end
   end
   return {Ready=lastReady[player]==true}
  end
  if action=='Snapshot' then clients[player]=true;watchers[player]=true end
  local now=os.clock()
  if last[player] and now-last[player]<0.25 then return {Error='Please wait.'} end
  last[player]=now
  if action=='Snapshot' then
   local state=snapshot(player)
   if state then lastReady[player]=stateReady(state) end
   return {State=state}
  end
  if action=='Claim' then
   local result=claim(player,kind,id,period)
   if result.State then lastReady[player]=stateReady(result.State) end
   return result
  end
  return {Error='Invalid quest request.'}
 end
 -- Retired clients can only claim the matching server-defined achievement.
 local legacy=Rep:FindFirstChild('AwardStandardQuest')
 if legacy then legacy.OnServerInvoke=function(player,id) return claim(player,'Achievements',id,0).Success==true end end
 Players.PlayerRemoving:Connect(function(player) clients[player]=nil;watchers[player]=nil;lastReady[player]=nil;lastWatch[player]=nil;busy[player]=nil;last[player]=nil;pending[player]=nil end)
 task.spawn(function()
  while true do
   task.wait(5)
   for player in watchers do
    if not player.Parent then clients[player]=nil;watchers[player]=nil;lastReady[player]=nil;lastWatch[player]=nil
    elseif clients[player] then
     local state=snapshot(player)
     if state then lastReady[player]=stateReady(state);changed:FireClient(player,state) end
    else
     local ready=claimable(player)
     if ready~=lastReady[player] then lastReady[player]=ready;changed:FireClient(player,{Ready=ready}) end
    end
   end
  end
 end)
end
return Service
