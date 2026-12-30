local Rep=game:GetService('ReplicatedStorage')
local Players=game:GetService('Players')
local Memory=game:GetService('MemoryStoreService')
local Messaging=game:GetService('MessagingService')
local Teleport=game:GetService('TeleportService')
local Http=game:GetService('HttpService')
local Rules=require(Rep.GameModules.MatchmakingConfig)
local Maps=require(Rep.MapIndex)
local Party=require(script.Parent.Party)
local Browser=require(script.Parent.Browser)
local Service={};Service.__index=Service
local function equal(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~='table' then return a==b end
 for k,v in a do if not equal(v,b[k]) then return false end end
 for k in b do if a[k]==nil then return false end end
 return true
end
local function profile(player,data)
 return {Username=player.Name,DisplayName=player.DisplayName,Level=data.Level or 0,Wins=data.Wins or 0,
  EasyWins=data.EasyWins or 0,NormalWins=data.NormalWins or 0,HardWins=data.HardWins or 0,
  SelectedTowers=table.clone(data.SelectedTowers or {}),SelectedSkins=table.clone(data.SelectedSkins or {}),
  CompletedMaps=data.CompletedMaps or {},HighestWaves=data.HighestWaves or {}}
end
function Service:Claim(userId,id)
 local now=os.time()
 local result=self.Membership:UpdateAsync(tostring(userId),function(old)
  if old and old.Id~='' and old.Id~=id and old.Until>now then return old end
  return {Id=id,Until=now+Rules.LeaseSeconds}
 end,Rules.LeaseSeconds)
 return result and result.Id==id
end
function Service:Release(userId,id)
 self.Membership:UpdateAsync(tostring(userId),function(old)
  if old and old.Id==id then return {Id='',Until=0} end
  return old
 end,Rules.LeaseSeconds)
end
function Service:Change(id,fn)
 return self.Parties:UpdateAsync(id,function(record,sortKey)
  if not record then return nil end
  fn(record)
  return record,sortKey
 end,Rules.LeaseSeconds)
end
function Service:Member(player)
 local data=self.GetData(player)
 if not data then error('Your player data is still loading.',0) end
 return {UserId=player.UserId,Name=player.Name,DisplayName=player.DisplayName,Server=self.Server,
  LastSeen=os.time(),Profile=profile(player,data),Color={self.Random:NextInteger(50,240),self.Random:NextInteger(50,240),self.Random:NextInteger(50,240)}}
end
function Service:Error(player,message)
 if player.Parent then self.Update:FireClient(player,{Error=message}) end
end
function Service:Attach(roster,actor,id,passive)
 self.Passive=self.Passive or {}
 for _,member in roster do
  self.Local[member.UserId]=id
  self.Passive[member.UserId]=if passive or member~=actor then id else nil
 end
end
function Service:Apply(record)
 local cached=self.Cache[record.Id]
 if cached and cached.Version>record.Version then record=cached end
 self.Cache[record.Id]=record
 for _,player in Players:GetPlayers() do
  if self.Local[player.UserId]==record.Id then
   if record.Status=='Closed' or not Party.Member(record,player.UserId) then
    self.Local[player.UserId]=nil;pcall(self.Release,self,player.UserId,record.Id)
    if self.Passive then self.Passive[player.UserId]=nil end
    local removed=record.Removed and record.Removed[tostring(player.UserId)]
    self.Update:FireClient(player,{Closed=true,Id=record.Id,Version=record.Version,Kicked=removed and removed.Reason=='Kicked'})
   else
    self.Update:FireClient(player,{Lobby=Party.Snapshot(record),Passive=self.Passive~=nil and self.Passive[player.UserId]==record.Id})
    if record.Status=='Launching' then task.spawn(function() self:LaunchLocal(player,record) end) end
   end
  end
 end
 local used=false;for _,id in self.Local do if id==record.Id then used=true;break end end
 if not used then self.Cache[record.Id]=nil end
end
function Service:Notify(record,previous)
 if self.Browser then pcall(self.Browser.Publish,self.Browser,record) end
 self:Apply(record)
 local servers={}
 for _,list in {record.Members,previous and previous.Members or {}} do for _,member in list do servers[member.Server]=true end end
 for server in servers do
  if server~=self.Server then pcall(Messaging.PublishAsync,Messaging,'TDRMM:'..server,{Id=record.Id}) end
 end
end
function Service:_Create(player,input,roster)
 roster=roster or {player}
 for _,member in roster do if self.Local[member.UserId] then return nil,'Everyone in your party must leave their current lobby first.' end end
 local settings,message=Rules.Validate(input,Maps);if not settings then return nil,message end
 if settings.MaxPlayers<#roster then return nil,'Choose a lobby size that fits everyone in your party.' end
 local region=self.Browser and self.Browser:Region(player) or 'ANY'
 local members={}
 for _,member in roster do
  if not self.GetData(member) then return nil,member.Name..' is still loading their data.' end
  table.insert(members,self:Member(member))
 end
 local id=Http:GenerateGUID(false)
 local claimed={}
 local record={Id=id,Name=player.Name,Region=region,HostId=player.UserId,HostServer=self.Server,Settings=settings,Members=members,Version=1,Status='Open',Created=os.time()}
 members[1].Color={255,255,0}
 local ok,err=pcall(function()
  for _,member in roster do
   if not self:Claim(member.UserId,id) then error('A party member is already in another lobby.') end
   table.insert(claimed,member)
  end
  if settings.Visibility=='Private' then
   for _=1,8 do
    local alphabet='ABCDEFGHJKLMNPQRSTUVWXYZ23456789';local code=''
    for _=1,6 do local n=self.Random:NextInteger(1,#alphabet);code..=alphabet:sub(n,n) end
    local claimed=self.Codes:UpdateAsync(code,function(old)
     if old and old.Until>os.time() then return old end
     return {Id=id,Until=os.time()+Rules.LeaseSeconds}
    end,Rules.LeaseSeconds)
    if claimed.Id==id then record.Code=code;break end
   end
   if not record.Code then error('Unable to create an invite code.') end
  end
  self.Parties:SetAsync(id,record,Rules.LeaseSeconds,record.Created)
  if self.Groups then for _,member in roster do if not self.Groups:Present(member) then error('A party member left during lobby creation.') end end end
 end)
 if not ok then
  pcall(self.Change,self,id,function(current) current.Status='Closed';current.Version+=1 end)
  for _,member in claimed do pcall(self.Release,self,member.UserId,id) end
  if record.Code then pcall(function()
   self.Codes:UpdateAsync(record.Code,function(old) return if old and old.Id==id then {Id='',Until=0} else old end,Rules.LeaseSeconds)
  end) end
  return nil,'Unable to create lobby for the full party. Please retry.'
 end
 self:Attach(roster,player,id)
 self:Notify(record)
 return Party.Snapshot(record)
end
function Service:Create(player,input)
 if self.Groups then return self.Groups:WithGroup(player,true,function(_,roster) return self:_Create(player,input,roster) end) end
 return self:_Create(player,input)
end
-- Public IDs cannot bypass private invite credentials or the atomic capacity check.
function Service:_Join(player,id,code,roster,passive)
 roster=roster or {player}
 for _,member in roster do if self.Local[member.UserId] then return nil,'Everyone in your party must leave their current lobby first.' end end
 if code then
  if type(code)~='string' then return nil,'No lobbies found' end
  code=code:match('^%s*(.-)%s*$')
  if #code~=6 then return nil,'No lobbies found' end
  local entry=self.Codes:GetAsync(string.upper(code))
  if id and entry and id~=entry.Id then return nil,'That lobby is no longer available.' end
  id=entry and entry.Id
 end
 if type(id)~='string' or #id>80 then return nil,if code then 'No lobbies found' else 'Lobby not found.' end
 local before=self.Parties:GetAsync(id)
 if not before or before.Status~='Open' then return nil,if code then 'No lobbies found' else 'Lobby is unavailable.' end
 if before.Settings.Visibility=='Private' and (not code or before.Code~=string.upper(code)) then return nil,'Use the private invite code.' end
 local members={}
 for _,member in roster do
  if not self.GetData(member) then return nil,member.Name..' is still loading their data.' end
  table.insert(members,self:Member(member))
 end
 local claimed={}
 local accepted,reason=false,nil
 local ok,record=pcall(function()
  for _,member in roster do
   if not self:Claim(member.UserId,id) then error('A party member is already in another lobby.') end
   table.insert(claimed,member)
  end
  if self.Groups then for _,member in roster do if not self.Groups:Present(member) then error('A party member left while joining.') end end end
  return self:Change(id,function(current)
   accepted=false;reason=nil
   local copy=table.clone(current);copy.Members=table.clone(current.Members)
   if current.Removed then copy.Removed=table.clone(current.Removed) end
   for _,member in members do
    local success,message=Party.Join(copy,table.clone(member))
    if not success then reason=message;return end
   end
   for key,value in copy do current[key]=value end
   accepted=true
  end)
 end)
 if not ok or not accepted then
  for _,member in claimed do pcall(self.Release,self,member.UserId,id) end
  if ok and record and self.Browser then pcall(self.Browser.Publish,self.Browser,record) end
  return nil,reason or 'Unable to join lobby.',{Id=id,Full=reason=='Lobby is full.'}
 end
 if self.Groups then
  local present=true
  for _,member in roster do if not self.Groups:Present(member) then present=false end end
  if not present then
   local rolledBack=self:Change(id,function(current)
    for i=#current.Members,1,-1 do
     local member=current.Members[i]
     for _,joining in roster do
      if joining.UserId==member.UserId and not Party.Member(before,member.UserId) then table.remove(current.Members,i);current.Version+=1;break end
     end
    end
   end)
   for _,member in claimed do pcall(self.Release,self,member.UserId,id) end
   if rolledBack then self:Notify(rolledBack,before) end
   return nil,'A party member left while joining the lobby.'
  end
 end
 self:Attach(roster,player,id,passive)
 self:Notify(record,before)
 return Party.Snapshot(record)
end
function Service:Join(player,id,code)
 if self.Groups then return self.Groups:WithGroup(player,true,function(_,roster) return self:_Join(player,id,code,roster) end) end
 return self:_Join(player,id,code)
end
function Service:_Leave(player,target,roster)
 local id=self.Local[player.UserId];if not id then return nil,'You are not in a lobby.' end
 local before=self.Parties:GetAsync(id);if not before then self.Local[player.UserId]=nil;if self.Passive then self.Passive[player.UserId]=nil end;self:Release(player.UserId,id);return nil end
 local accepted,reason
 local record=self:Change(id,function(current)
  if target then accepted,reason=Party.Kick(current,player.UserId,target)
  else
   accepted,reason=Party.Leave(current,player.UserId)
   if accepted and current.Status~='Closed' then
    for _,member in roster or {} do if member~=player and self.Local[member.UserId]==id then Party.Leave(current,member.UserId) end end
   end
  end
 end)
 if not accepted then return nil,reason end
 if target then self:Release(target,id)
 elseif record.Status~='Closed' then
  self:Release(player.UserId,id)
  for _,member in roster or {} do if member~=player and not Party.Member(record,member.UserId) then self:Release(member.UserId,id) end end
 end
 if record.Status=='Closed' then for _,member in before.Members do self:Release(member.UserId,id) end end
 self:Notify(record,before)
 return true
end
function Service:Leave(player,target)
 if not self.Groups then return self:_Leave(player,target) end
 return self.Groups:WithGroup(player,false,function(group,roster)
  local leader=group.LeaderId==player.UserId
  local success,err=self:_Leave(player,target,not target and leader and roster or nil)
  if not success then return nil,err end
  local removed=if target then Players:GetPlayerByUserId(target) elseif not leader then player else nil
  if removed and self.Groups.Groups[removed.UserId]==group then
   self.Groups:Publish(self.Groups:Detach(removed))
   if target then self.Groups.Options.Send(removed,{Error='You were kicked from the party. You need a new invitation to rejoin.'}) end
  end
  return true
 end)
end
function Service:_StartLobby(player)
 local id=self.Local[player.UserId];if not id then return nil,'No lobby selected.' end
 local nonce=Http:GenerateGUID(false)
 local accepted,reason
 local record=self:Change(id,function(current)
  accepted,reason=Party.Start(current,player.UserId)
  if accepted then current.LaunchId=nonce;current.ReservingAt=os.time() end
 end)
 if not accepted then return nil,reason end
 self:Notify(record)
 local ok,err=pcall(function()
  local access,reserved=Teleport:ReserveServerAsync(Rules.GamePlaceId)
  local ticket={Id=nonce,PartyId=id,Settings=record.Settings,Members=record.Members,ReservedId=reserved,
   AccessCode=access,PlaceId=Rules.GamePlaceId,LobbyPlaceId=game.PlaceId,Created=os.time()}
  self.Tickets:SetAsync(nonce,ticket,Rules.TicketSeconds)
  record=self:Change(id,function(current)
   if current.Status~='Reserving' or current.LaunchId~=nonce then error('Launch cancelled.') end
   current.Status='Launching';current.Ticket=nonce;current.Version+=1
  end)
 end)
 if not ok then
  record=self:Change(id,function(current) if current.LaunchId==nonce then current.Status='Open';current.LaunchId=nil;current.Version+=1 end end)
  self:Notify(record);return nil,'Unable to reserve the match. Please retry.'
 end
 self:Notify(record)
 return true
end
function Service:StartLobby(player)
 if self.Groups then return self.Groups:WithGroup(player,true,function() return self:_StartLobby(player) end) end
 return self:_StartLobby(player)
end
function Service:LaunchLocal(player,record)
 if self.Teleporting[player] then return end
 -- Claim the local attempt before the yielding MemoryStore read.
 local attempt={Attempts=0,Deadline=os.clock()+60}
 self.Teleporting[player]=attempt
 local ok,ticket=pcall(self.Tickets.GetAsync,self.Tickets,record.Ticket)
 if not ok or not ticket or not Party.Member(record,player.UserId) then
  self.Teleporting[player]=nil;self:Error(player,'Unable to load the match reservation. Retrying shortly.');return
 end
 attempt.Ticket=ticket
 local function send()
  if self.Teleporting[player]~=attempt or not player.Parent or attempt.Sending or attempt.Attempts>=3 then return end
  attempt.Sending=true
  attempt.Attempts+=1
  local savedOk,saved=pcall(self.SaveData,player)
  if not savedOk or saved~=true then
   attempt.Sending=false
   if attempt.Attempts<3 then task.delay(3,send) else self:Error(player,'Unable to save your data before teleporting. Please rejoin the lobby.') end
   return
  end
  local options=Instance.new('TeleportOptions');options.ReservedServerAccessCode=ticket.AccessCode
  options:SetTeleportData({MatchmakingTicket=ticket.Id})
  local ok=pcall(Teleport.TeleportAsync,Teleport,ticket.PlaceId,{player},options)
  if not ok then
   if attempt.Attempts<3 then task.delay(3,send) else self:Error(player,'Teleport failed. Please rejoin the lobby.') end
  end
  attempt.Sending=false
 end
 attempt.Send=send
 send()
 task.delay(60,function()
  if self.Teleporting[player]==attempt and player.Parent then
   self.Teleporting[player]=nil;self:Error(player,'The match could not launch. Please leave and try again.')
   local latest=self:Change(record.Id,function(current) if current.Ticket==record.Ticket then current.Status='Closed';current.Version+=1 end end)
   if latest then self:Notify(latest) end
  end
 end)
end
function Service:GetProfile(player,id)
 local partyId=self.Local[player.UserId]
 local record=partyId and self.Cache[partyId]
 local member=record and Party.Member(record,id)
 return member and member.Profile
end
function Service:Tick()
 local ids={}
 for _,player in Players:GetPlayers() do local id=self.Local[player.UserId];if id then ids[id]=true end end
 for id in ids do
  local changed=false
  local previousVersion=self.Cache[id] and self.Cache[id].Version
  local record=self:Change(id,function(current)
   if current.Status=='Closed' then return end
   local now=os.time()
   local host=Party.Member(current,current.HostId)
   if not host or now-host.LastSeen>Rules.StaleSeconds then current.Status='Closed';current.Version+=1;changed=true;return end
   for i=#current.Members,1,-1 do
    local member=current.Members[i]
    if now-member.LastSeen>Rules.StaleSeconds then table.remove(current.Members,i);current.Version+=1;changed=true
    elseif member.Server==self.Server then
     local player=Players:GetPlayerByUserId(member.UserId)
     local data=player and self.GetData(player)
     if data then
      member.LastSeen=now
      local latest=profile(player,data)
      if not equal(member.Profile,latest) then member.Profile=latest;current.Version+=1;changed=true end
     end
    end
   end
   if current.Status=='Reserving' and now-current.ReservingAt>60 then current.Status='Open';current.LaunchId=nil;current.Version+=1;changed=true end
  end)
  if record then
   self.Cache[id]=record
   if record.Code and record.Status~='Closed' then
    self.Codes:UpdateAsync(record.Code,function(old)
     if old and old.Id~=id and old.Until>os.time() then return old end
     return {Id=id,Until=os.time()+Rules.LeaseSeconds}
    end,Rules.LeaseSeconds)
   end
   if changed then self:Notify(record) elseif record.Version~=previousVersion then self:Apply(record) end
   local host=Party.Member(record,record.HostId)
   if self.Browser and host and host.Server==self.Server and not changed then pcall(self.Browser.Publish,self.Browser,record) end
   for _,player in Players:GetPlayers() do
    if self.Local[player.UserId]==id then
     if record.Status=='Closed' or not Party.Member(record,player.UserId) then self:Apply(record)
     else self:Claim(player.UserId,id);if record.Status=='Launching' then task.spawn(function() self:LaunchLocal(player,record) end) end end
    end
   end
  else
   for _,player in Players:GetPlayers() do if self.Local[player.UserId]==id then
    self.Local[player.UserId]=nil;if self.Passive then self.Passive[player.UserId]=nil end
    self:Release(player.UserId,id);self.Update:FireClient(player,{Closed=true,Id=id})
   end end
   self.Cache[id]=nil
  end
 end
end
function Service.Start(getData,saveData)
 local self=setmetatable({GetData=getData,SaveData=saveData,Server=game.JobId~='' and game.JobId or Http:GenerateGUID(false),
  Local={},Cache={},Teleporting={},Passive={},Random=Random.new()},Service)
 self.Browser=Browser.new()
 self.Parties=Memory:GetSortedMap(Rules.StoreName..'_Parties')
 self.Membership=Memory:GetHashMap(Rules.StoreName..'_Members')
 self.Codes=Memory:GetHashMap(Rules.StoreName..'_Codes')
 self.Tickets=Memory:GetHashMap(Rules.StoreName..'_Tickets')
 local function remote(name,class)
  local object=Rep:FindFirstChild(name);if not object then object=Instance.new(class);object.Name=name;object.Parent=Rep end
  assert(object:IsA(class));return object
 end
 self.Update=remote('MatchmakingState','RemoteEvent')
 local request=remote('MatchmakingRequest','RemoteFunction')
 local browse=remote('MatchmakingBrowse','RemoteFunction')
 local browseBusy,browseLast={},{}
 browse.OnServerInvoke=function(player,input)
  if browseBusy[player] then return {RetryAfter=2} end
  if browseLast[player] and os.clock()-browseLast[player]<2 then return {RetryAfter=2} end
  browseBusy[player]=true;browseLast[player]=os.clock()
  local ok,result=pcall(self.Browser.List,self.Browser,player,input)
  browseBusy[player]=nil
  return if ok then result else {Error='Unable to load lobbies. Please try again.'}
 end
 local busy,last={},{}
 request.OnServerInvoke=function(player,action,arg)
  if busy[player] or (last[player] and os.clock()-last[player]<0.5) then return {Error='Please wait a moment.'} end
  busy[player]=true;last[player]=os.clock()
  local ok,result=pcall(function()
   if action=='Status' then
    local id=self.Local[player.UserId]
    return {Lobby=id and self.Cache[id] and Party.Snapshot(self.Cache[id]),Passive=id~=nil and self.Passive[player.UserId]==id}
   elseif action=='Create' then local lobby,err=self:Create(player,arg);return {Lobby=lobby,Error=err}
   elseif action=='JoinCode' then local lobby,err=self:Join(player,nil,arg);return {Lobby=lobby,Error=err}
   elseif action=='JoinPublic' then local lobby,err,unavailable=self:Join(player,arg);return {Lobby=lobby,Error=err,Unavailable=unavailable}
   elseif action=='Leave' then local success,err=self:Leave(player);return {Success=success,Error=err}
   elseif action=='Kick' then
    if type(arg)~='number' then return {Error='Invalid member.'} end
    local success,err=self:Leave(player,arg);return {Success=success,Error=err}
   elseif action=='Start' then local success,err=self:StartLobby(player);return {Success=success,Error=err} end
   return {Error='Invalid request.'}
  end)
  busy[player]=nil
  if not ok then warn('Matchmaking request failed: '..tostring(result));return {Error='Matchmaking is unavailable. Please retry.'} end
  return result
 end
 self.Groups=require(script.Parent.SocialParty).Start(self,Players,Rep)
 task.spawn(function()
  while not self.Subscription do
   local ok,subscription=pcall(Messaging.SubscribeAsync,Messaging,'TDRMM:'..self.Server,function(message)
    local id=message.Data and message.Data.Id
    if type(id)=='string' then task.spawn(function() local ok,record=pcall(self.Parties.GetAsync,self.Parties,id);if ok and record then self:Apply(record) end end) end
   end)
   if ok then self.Subscription=subscription else task.wait(15) end
  end
 end)
 task.spawn(function() while true do task.wait(Rules.HeartbeatSeconds);local ok,err=pcall(self.Tick,self);if not ok then warn('Matchmaking heartbeat failed: '..tostring(err)) end end end)
 Players.PlayerRemoving:Connect(function(player)
  task.spawn(function()
   local id=self.Local[player.UserId];local record=id and self.Cache[id]
   if record and record.Status=='Open' then pcall(self._Leave,self,player) end
   self.Local[player.UserId]=nil;self.Teleporting[player]=nil;busy[player]=nil;last[player]=nil
   self.Passive[player.UserId]=nil
   browseBusy[player]=nil;browseLast[player]=nil;self.Browser:Forget(player)
   local used=false;for _,other in self.Local do if other==id then used=true;break end end
   if id and not used then self.Cache[id]=nil end
  end)
 end)
 local function loadRegion(player) task.spawn(function() self.Browser:Region(player) end) end
 Players.PlayerAdded:Connect(loadRegion)
 for _,player in Players:GetPlayers() do loadRegion(player) end
 Teleport.TeleportInitFailed:Connect(function(player,_,_,placeId,options)
  local attempt=self.Teleporting[player]
  if attempt and attempt.Ticket and options and options.ReservedServerAccessCode==attempt.Ticket.AccessCode and placeId==attempt.Ticket.PlaceId and attempt.Attempts<3 and os.clock()<attempt.Deadline then task.delay(3,attempt.Send) end
 end)
 return self
end
return Service
