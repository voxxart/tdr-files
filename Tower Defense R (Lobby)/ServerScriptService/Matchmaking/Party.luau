-- Pure transformations run inside MemoryStore UpdateAsync; never yield or publish here.
local Party={}
function Party.Join(record,member)
 if record.Status~='Open' then return false,'Lobby is launching or closed.' end
 for index,other in record.Members do
  if other.UserId==member.UserId then
   if record.Removed then record.Removed[tostring(member.UserId)]=nil end
   member.Color=other.Color;record.Members[index]=member;record.Version+=1;return true
  end
 end
 if #record.Members>=record.Settings.MaxPlayers then return false,'Lobby is full.' end
 if record.Removed then record.Removed[tostring(member.UserId)]=nil end
 table.insert(record.Members,member);record.Version+=1
 return true
end
function Party.Leave(record,id)
 if record.Status~='Open' then return false,'Lobby is launching.' end
 if id==record.HostId then record.Status='Closed';record.Version+=1;return true end
 for i,member in record.Members do
  if member.UserId==id then table.remove(record.Members,i);record.Version+=1;return true end
 end
 return false,'You are not in that lobby.'
end
function Party.Kick(record,actor,target)
 if actor~=record.HostId or target==record.HostId then return false,'Only the host can kick other members.' end
 local success,reason=Party.Leave(record,target)
 if success then
  record.Removed=record.Removed or {}
  record.Removed[tostring(target)]={Reason='Kicked',Version=record.Version}
  local entries={};for id,value in record.Removed do table.insert(entries,{Id=id,Version=value.Version}) end
  table.sort(entries,function(a,b) return a.Version<b.Version end)
  for i=1,#entries-32 do record.Removed[entries[i].Id]=nil end
 end
 return success,reason
end
function Party.Start(record,actor)
 if actor~=record.HostId then return false,'Only the host can start.' end
 if record.Status~='Open' then return false,'Lobby is already launching.' end
 record.Status='Reserving';record.Version+=1;return true
end
function Party.Member(record,id)
 for _,member in record.Members do if member.UserId==id then return member end end
end
function Party.Snapshot(record)
 local members={}
 for _,member in record.Members do
  table.insert(members,{UserId=member.UserId,Name=member.Name,DisplayName=member.DisplayName,
   Level=member.Profile.Level,Color=member.Color})
 end
 return {Id=record.Id,Name=record.Name,Region=record.Region,HostId=record.HostId,Settings=record.Settings,Members=members,Status=record.Status,
  Code=record.Settings.Visibility=='Private' and record.Code or nil,Version=record.Version}
end
return Party
