-- TeleportData is a lookup token only. Settings/roster come from server-written MemoryStore.
local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local Memory=game:GetService('MemoryStoreService')
local Teleport=game:GetService('TeleportService')
local Messaging=game:GetService('MessagingService')
local ServerStorage=game:GetService('ServerStorage')
local Rules=require(Rep.GameModules.MatchmakingConfig)
local Maps=require(Rep.MapIndex)
local tickets=Memory:GetHashMap(Rules.StoreName..'_Tickets')
local membership=Memory:GetHashMap(Rules.StoreName..'_Members')
local Admission={}
local loaded=false
local settings
local cancelled=false
local function joinToken(player)
 local ok,data=pcall(player.GetJoinData,player)
 return ok and data and data.TeleportData and data.TeleportData.MatchmakingTicket
end
local function hasMember(ticket,id)
 for _,member in ticket.Members do if member.UserId==id then return true end end
 return false
end
local function releaseMembership(ticket)
 for _,member in ticket.Members do
  pcall(function() membership:UpdateAsync(tostring(member.UserId),function(old)
   return if old and old.Id==ticket.PartyId then {Id='',Until=0} else old
  end,Rules.LeaseSeconds) end)
 end
end
local function returnToLobby(ticket,message)
 cancelled=true
 pcall(function()
  Memory:GetSortedMap(Rules.StoreName..'_Parties'):UpdateAsync(ticket.PartyId,function(record,key)
   if not record or record.Ticket~=ticket.Id then return nil end
   record.Status='Closed';record.Version+=1;return record,key
  end,Rules.LeaseSeconds)
 end)
 releaseMembership(ticket)
 local servers={}
 for _,member in ticket.Members do if member.Server then servers[member.Server]=true end end
 for server in servers do pcall(function() Messaging:PublishAsync('TDRMM:'..server,{Id=ticket.PartyId}) end) end
 workspace.Info.Message.Value=message
 local roster=Players:GetPlayers()
 if #roster>0 then
  local ok=pcall(Teleport.TeleportAsync,Teleport,ticket.LobbyPlaceId,roster)
  if not ok then for _,player in roster do player:Kick(message..' Please rejoin the lobby.') end end
 end
 error(message,0)
end
function Admission.Get()
 if loaded then return settings end
 local first=Players:GetPlayers()[1]
 local token=first and joinToken(first)
 if not token then loaded=true;return nil end
 if type(token)~='string' or #token>80 then error('Invalid matchmaking ticket.',0) end
 local ticket=tickets:GetAsync(token)
 if not ticket or ticket.Id~=token or ticket.PlaceId~=game.PlaceId or ticket.ReservedId~=game.PrivateServerId then
  first:Kick('This matchmaking reservation is invalid or expired.');error('Invalid reservation.',0)
 end
 local valid,message=Rules.Validate(ticket.Settings,Maps)
 if not valid then returnToLobby(ticket,message) end
 local function validate(player)
  if cancelled then
   task.spawn(function()
    local ok=pcall(Teleport.TeleportAsync,Teleport,ticket.LobbyPlaceId,{player})
    if not ok then player:Kick('This match was cancelled. Please rejoin the Lobby.') end
   end)
   return false
  end
  if joinToken(player)~=token or not hasMember(ticket,player.UserId) then
   player:Kick('You are not a member of this match reservation.');return false
  end
  return true
 end
 Players.PlayerAdded:Connect(validate)
 local deadline=os.clock()+Rules.ArrivalSeconds
 while true do
  local present={}
  for _,player in Players:GetPlayers() do if validate(player) then present[player.UserId]=true end end
  local complete=true
  for _,member in ticket.Members do local player=Players:GetPlayerByUserId(member.UserId)
   if not present[member.UserId] or not player or not _G.DataStore or not _G.DataStore.GetPlayerData(player) then complete=false;break end end
  if complete then break end
  if os.clock()>=deadline then returnToLobby(ticket,'Unable to assemble the full party.') end
  workspace.Info.Message.Value='Waiting for your party...'
  task.wait(0.5)
 end
 if not ServerStorage.Maps:FindFirstChild(valid.Map) or not ServerStorage.Modes:FindFirstChild(valid.Mode) then
  returnToLobby(ticket,'The selected map or mode is not installed in this game server.')
 end
 if valid.Mode=='Casual' and not game.ServerScriptService.Main:FindFirstChild('CasualWaves') then
  returnToLobby(ticket,'Casual mode gameplay is not installed yet.')
 end
 local modifiers=workspace.Info.Modifiers
 for id in valid.Modifiers do
  local flag=modifiers:FindFirstChild(Rules.Modifiers[id].Name)
  if not flag or not flag:IsA('BoolValue') then returnToLobby(ticket,'The selected modifier is not installed: '..id) end
 end
 for _,flag in modifiers:GetChildren() do if flag:IsA('BoolValue') then flag.Value=false end end
 for id in valid.Modifiers do modifiers[Rules.Modifiers[id].Name].Value=true end
 workspace.Info:SetAttribute('MatchmakingRewardMultiplier',Rules.Reward(valid,Maps))
 workspace.Info:SetAttribute('MatchmakingPartyId',ticket.PartyId)
 settings=valid;loaded=true
 -- Release source-lobby membership only if it still belongs to this reservation.
 releaseMembership(ticket)
 return settings
end
return Admission
