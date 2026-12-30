-- Session-only lobby parties. Matchmaking lobbies keep their separate MemoryStore lifecycle.
local Social={}
Social.__index=Social
local MAX_MEMBERS=4
local function addGroup(affected,group)
 if group then for _,player in group.Members do affected[player.UserId]=true end end
end
function Social.new(options)
 return setmetatable({Options=options,Groups={},Invites={},Watching={},Gone=setmetatable({}, {__mode='k'}),Sequence=0,Version=1},Social)
end
function Social:Ensure(player)
 local group=self.Groups[player.UserId]
 if group then return group end
 self.Sequence+=1
 group={Id=tostring(player.UserId)..':'..self.Sequence,LeaderId=player.UserId,Members={player}}
 self.Groups[player.UserId]=group
 return group
end
function Social:Present(player)
 return player and not self.Gone[player] and self.Options.Present(player)
end
function Social:Profile(player)
 local data=self.Options.GetData(player)
 local stats=player:FindFirstChild('leaderstats');local level=stats and stats:FindFirstChild('Level')
 return {UserId=player.UserId,Name=player.Name,Level=(data and data.Level) or (level and level.Value) or 0}
end
function Social:Snapshot(player)
 local group=self:Ensure(player)
 local members={}
 for _,member in group.Members do table.insert(members,self:Profile(member)) end
 local invites={}
 for id,invited in self.Invites[player.UserId] or {} do
  local leader=invited.Members[1]
  if leader and invited.LeaderId==id and self.Groups[id]==invited and self:Present(leader) then
   local row=self:Profile(leader);row.PartySize=#invited.Members;table.insert(invites,row)
  end
 end
 table.sort(invites,function(a,b) return a.UserId<b.UserId end)
 local outgoing={}
 if group.LeaderId==player.UserId then
  for target,invitations in self.Invites do if invitations[player.UserId]==group then outgoing[tostring(target)]=true end end
 end
 local snapshot={Version=self.Version,Party={Id=group.Id,LeaderId=group.LeaderId,Members=members},Invites=invites,Outgoing=outgoing}
 if self.Watching[player.UserId] then
  snapshot.Players={}
  for _,other in self.Options.GetPlayers() do if other~=player and self:Present(other) then table.insert(snapshot.Players,self:Profile(other)) end end
  table.sort(snapshot.Players,function(a,b) return string.lower(a.Name)<string.lower(b.Name) end)
 end
 return snapshot
end
function Social:Publish(affected,notices)
 self.Version+=1
 for id in affected or {} do
  local player=self.Options.FindPlayer(id)
  if self:Present(player) then
   local snapshot=self:Snapshot(player)
   if notices and notices[id] then
    snapshot.Notification=table.clone(notices[id]);snapshot.Notification.Id='party:'..self.Version..':'..tostring(id)
   end
   self.Options.Send(player,snapshot)
  end
 end
end
function Social:RosterChanged(player)
 local affected={};addGroup(affected,self.Groups[player.UserId])
 for id in self.Watching do affected[id]=true end
 -- Pending invitation cards show the inviter's current level too.
 for id,invitations in self.Invites do if invitations[player.UserId] then affected[id]=true end end
 self:Publish(affected)
end
function Social:WithGroups(player,extra,leaderOnly,callback)
 if not self:Present(player) then return nil,'Player is no longer in this server.' end
 local group=self:Ensure(player)
 if leaderOnly and group.LeaderId~=player.UserId then return nil,'Only your party leader can do that.' end
 local groups={group}
 if extra and extra~=group then table.insert(groups,extra) end
 for _,current in groups do if current.Busy then return nil,'Your party is updating. Please try again.' end end
 for _,current in groups do current.Busy=true end
 local result=table.pack(pcall(callback,group,table.clone(group.Members)))
 for _,current in groups do current.Busy=false end
 if not result[1] then
  self.Options.Warn('Lobby party operation failed: '..tostring(result[2]))
  return nil,'Party service is unavailable. Please try again.'
 end
 return table.unpack(result,2,result.n)
end
function Social:WithGroup(player,leaderOnly,callback)
 return self:WithGroups(player,nil,leaderOnly,callback)
end
function Social:CancelInvites(group,affected)
 for id,invitations in self.Invites do
  if invitations[group.LeaderId]==group then invitations[group.LeaderId]=nil;affected[id]=true end
  if not next(invitations) then self.Invites[id]=nil end
 end
end
function Social:Detach(player,affected)
 local group=self.Groups[player.UserId]
 if not group or not table.find(group.Members,player) then return end
 affected=affected or {};addGroup(affected,group)
 local notices={}
 for _,member in group.Members do
  if member~=player then notices[member.UserId]={Kind='Join',Text=player.Name..' has Left the Party'} end
 end
 if group.LeaderId==player.UserId then
  self:CancelInvites(group,affected)
  for _,member in group.Members do self.Groups[member.UserId]=nil end
  for _,member in group.Members do if self:Present(member) then self:Ensure(member) end end
 else
  for i,member in group.Members do if member==player then table.remove(group.Members,i);break end end
  self.Groups[player.UserId]=nil
  if self:Present(player) then self:Ensure(player) end
 end
 return affected,notices
end
function Social:Invite(player,id)
 if type(id)~='number' or id%1~=0 or id==player.UserId then return nil,'Choose another player.' end
 local target=self.Options.FindPlayer(id)
 if not self:Present(target) then return nil,'That player is no longer in this server.' end
 local other=self:Ensure(target)
 return self:WithGroups(player,other,true,function(group)
  if self.Groups[id]==group then return nil,'Error: '..target.Name..' is Already in Party' end
  local invitations=self.Invites[id] or {}
  if invitations[player.UserId] then return nil,'Error: Already an Outgoing Invite' end
  if #group.Members>=MAX_MEMBERS then return nil,'Your party is full.' end
  local allowed,reason=self.Options.CanEdit(group)
  if not allowed then return nil,reason end
  local count=0;for _ in invitations do count+=1 end
  if count>=32 then return nil,'That player has too many pending invitations.' end
  invitations[player.UserId]=group;self.Invites[id]=invitations
  self:Publish({[id]=true,[player.UserId]=true},{
   [player.UserId]={Kind='Message',Text='Invited '..target.Name},
   [id]={Kind='Message',Text=player.Name..' Invited You to Their Party'},
  })
  return true
 end)
end
function Social:Respond(player,id,accept)
 if type(id)~='number' or id%1~=0 then return nil,'Invalid invitation.' end
 local invitations=self.Invites[player.UserId]
 local invited=invitations and invitations[id]
 if not invited or self.Groups[id]~=invited then return nil,'This invitation is no longer available.' end
 return self:WithGroups(player,invited,false,function(old)
  if not (self.Invites[player.UserId] and self.Invites[player.UserId][id]==invited) then return nil,'This invitation is no longer available.' end
  local leader=invited.Members[1]
  if not self:Present(leader) then return nil,'The party leader has left.' end
  if not accept then
   self.Invites[player.UserId][id]=nil
   if not next(self.Invites[player.UserId]) then self.Invites[player.UserId]=nil end
   self:Publish({[player.UserId]=true,[id]=true},{[id]={Kind='Error',Text=player.Name..' Declined Your Party Request'}})
   return true
  end
  if old==invited then return nil,'You are already in this party.' end
  if #invited.Members>=MAX_MEMBERS then return nil,'That party is full.' end
  local allowed,reason=self.Options.CanEdit(old)
  if allowed then allowed,reason=self.Options.CanEdit(invited) end
  if not allowed then return nil,reason end
  local moved,message=self.Options.BeforeJoin(player,leader)
  if not moved then return nil,message end
  if not self:Present(player) or not self:Present(leader) or self.Groups[id]~=invited then return nil,'The party is no longer available.' end
  local affected={};addGroup(affected,old);addGroup(affected,invited)
  local _,notices=self:Detach(player,affected)
  notices=notices or {}
  local solo=self.Groups[player.UserId]
  if solo then self:CancelInvites(solo,affected) end
  self.Groups[player.UserId]=invited;table.insert(invited.Members,player)
  self.Invites[player.UserId][id]=nil
  if not next(self.Invites[player.UserId]) then self.Invites[player.UserId]=nil end
  for _,member in invited.Members do
   if member~=player then notices[member.UserId]={Kind='Join',Text=player.Name..' Joined the Party'} end
  end
  self:Publish(affected,notices)
  return true
 end)
end
function Social:Leave(player)
 return self:WithGroup(player,false,function(group)
  if group.LeaderId==player.UserId then return nil,'You are already leading your own party.' end
  local allowed,reason=self.Options.CanEdit(group)
  if not allowed then return nil,reason end
  local removed,message=self.Options.BeforeRemove(player)
  if not removed then return nil,message end
  self:Publish(self:Detach(player))
  return true
 end)
end
function Social:Kick(player,id)
 if type(id)~='number' or id%1~=0 then return nil,'Invalid party member.' end
 return self:WithGroup(player,true,function(group)
  if id==player.UserId then return nil,'You cannot kick yourself.' end
  local target=self.Options.FindPlayer(id)
  if not target or self.Groups[id]~=group then return nil,'That player is not in your party.' end
  local allowed,reason=self.Options.CanEdit(group)
  if not allowed then return nil,reason end
  local removed,message=self.Options.BeforeRemove(target)
  if not removed then return nil,message end
  local affected,notices=self:Detach(target)
  local invitations=self.Invites[id]
  if invitations then invitations[player.UserId]=nil end
  self:Publish(affected,notices)
  if self:Present(target) then self.Options.Send(target,{Error='You were kicked from the party. You need a new invitation to rejoin.'}) end
  return true
 end)
end
function Social:Remove(player)
 self.Gone[player]=true
 local affected,notices=self:Detach(player)
 affected=affected or {}
 for id in self.Watching do affected[id]=true end
 self.Invites[player.UserId]=nil;self.Watching[player.UserId]=nil
 self:Publish(affected,notices)
end
function Social.Start(matchmaking,players,rep)
 local function remote(name,class)
  local object=rep:FindFirstChild(name)
  if not object then object=Instance.new(class);object.Name=name;object.Parent=rep end
  assert(object:IsA(class),name..' must be a '..class)
  return object
 end
 local changed=remote('PartyState','RemoteEvent')
 local request=remote('PartyRequest','RemoteFunction')
 local self=Social.new({GetPlayers=function() return players:GetPlayers() end,
  FindPlayer=function(id) return players:GetPlayerByUserId(id) end,Present=function(p) return p.Parent==players end,
  GetData=matchmaking.GetData,Send=function(p,payload) changed:FireClient(p,payload) end,Warn=warn,
  CanEdit=function(group)
   for _,p in group.Members do
    local id=matchmaking.Local[p.UserId];local lobby=id and matchmaking.Cache[id]
    if id and (not lobby or lobby.Status~='Open') then return false,'Your matchmaking lobby is launching or updating.' end
   end
   return true
  end,
  BeforeJoin=function(p,leader)
   local id=matchmaking.Local[leader.UserId]
   local current=matchmaking.Local[p.UserId]
   if current and current~=id then return false,'Leave your matchmaking lobby before accepting this invitation.' end
   local currentLobby=current and matchmaking.Cache[current]
   if currentLobby and currentLobby.HostId==p.UserId then
    return false,'Leave the matchmaking lobby you host before joining another party.'
   end
   if id and not current then
    local record=matchmaking.Cache[id]
    if not record or record.Status~='Open' then return false,'The matchmaking lobby is launching or unavailable.' end
    local lobby,err=matchmaking:_Join(p,id,record.Settings.Visibility=='Private' and record.Code or nil,{p},true)
    return lobby~=nil,err
   end
   return true
  end,
  BeforeRemove=function(p)
   if not matchmaking.Local[p.UserId] then return true end
   return matchmaking:_Leave(p)
  end})
 local last,busy,connections={},{},{}
 local function connect(signal,callback,list) local c=signal:Connect(callback);table.insert(list,c) end
 request.OnServerInvoke=function(player,action,arg)
  if not self:Present(player) then return {Error='Player is no longer in this server.'} end
  -- A teardown unsubscribe is constant-time and must not be dropped behind a mutation/read throttle.
  if action=='Watch' and type(arg)=='table' and arg.Enabled==false and type(arg.Token)=='string' and #arg.Token<=80 then
   if self.Watching[player.UserId]==arg.Token then self.Watching[player.UserId]=nil end
   return {Success=true}
  end
  local read=action=='Status' or action=='Watch'
  local key=if read then 'Read' else 'Write'
  local times=last[player] or {};last[player]=times
  if busy[player] or (times[key] and os.clock()-times[key]<(if read then .15 else .25)) then return {Error='Please wait a moment.'} end
  busy[player]=true;times[key]=os.clock()
  local ok,result=pcall(function()
   if action=='Status' then return self:Snapshot(player) end
   if action=='Watch' then
    if type(arg)~='table' or type(arg.Token)~='string' or #arg.Token>80 then return {Error='Invalid party subscription.'} end
    if arg.Enabled==true then self.Watching[player.UserId]=arg.Token
    elseif self.Watching[player.UserId]==arg.Token then self.Watching[player.UserId]=nil end
    return self:Snapshot(player)
   end
   local success,err
   if action=='Invite' then success,err=self:Invite(player,arg)
   elseif action=='Accept' or action=='Decline' then success,err=self:Respond(player,arg,action=='Accept')
   elseif action=='Leave' then success,err=self:Leave(player)
   elseif action=='Kick' then success,err=self:Kick(player,arg)
   else return {Error='Invalid party request.'} end
   if not self:Present(player) then return {Error='Player is no longer in this server.'} end
   local snapshot=self:Snapshot(player);snapshot.Success=success;snapshot.Error=err;return snapshot
  end)
  busy[player]=nil
  if not ok then warn('Party request failed:',result);return {Error='Party service is unavailable. Please try again.'} end
  return result
 end
 local function added(player)
  if connections[player] then return end
  self.Gone[player]=nil;self:Ensure(player)
  local list={};connections[player]=list
  local observed={}
  local function levelAdded(value)
   if value.Name~='Level' or observed[value] then return end
   observed[value]=true;connect(value.Changed,function() self:RosterChanged(player) end,list)
   self:RosterChanged(player)
  end
  local function statsAdded(stats)
   if stats.Name~='leaderstats' or observed[stats] then return end
   observed[stats]=true;connect(stats.ChildAdded,levelAdded,list)
   local level=stats:FindFirstChild('Level');if level then levelAdded(level) end
  end
  connect(player.ChildAdded,statsAdded,list)
  local stats=player:FindFirstChild('leaderstats');if stats then statsAdded(stats) end
  self:RosterChanged(player)
 end
 players.PlayerAdded:Connect(added)
 players.PlayerRemoving:Connect(function(player)
  self:Remove(player);last[player]=nil;busy[player]=nil
  for _,c in connections[player] or {} do c:Disconnect() end
  connections[player]=nil
 end)
 for _,player in players:GetPlayers() do added(player) end
 return self
end
return Social
