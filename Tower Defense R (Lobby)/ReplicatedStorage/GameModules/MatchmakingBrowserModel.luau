-- Pure browser rules shared by the server directory and client pagination.
local Model={MaxPageSize=40,MaxPages=2,RefreshSeconds=5}
Model.Regions={NA=true,SA=true,EU=true,AS=true,OC=true,ME=true,AF=true,ANY=true}
function Model.Query(input,defaultRegion)
 if type(input)~='table' then return nil,'Invalid filters.' end
 local region=input.Region or defaultRegion or 'ANY'
 local mode=input.Mode or 'Any';local size=input.Size or 'Any';local modifiers=input.Modifiers or 'Any'
 if not Model.Regions[region] or not ({Any=true,Casual=true,Easy=true,Normal=true,Hard=true})[mode]
  or not ({Any=true,Duo=true,Trio=true,Squad=true})[size] or not ({Any=true,On=true,Off=true})[modifiers]
  or type(input.Capacity)~='number' or input.Capacity~=input.Capacity then return nil,'Invalid filters.' end
 return {Region=region,Mode=mode,Size=size,Modifiers=modifiers,Capacity=math.clamp(math.floor(input.Capacity),1,Model.MaxPageSize)}
end
function Model.Eligible(record,now,staleSeconds)
 local host
 for _,member in record.Members do if member.UserId==record.HostId then host=member;break end end
 return record.Status=='Open' and record.Settings.Visibility=='Public' and record.Settings.MaxPlayers>1
  and #record.Members<record.Settings.MaxPlayers and host~=nil and now-host.LastSeen<=staleSeconds
end
function Model.Matches(entry,query,now,staleSeconds)
 return entry.Active==true and now-entry.HostSeen<=staleSeconds and entry.Count<entry.Settings.MaxPlayers
  and entry.Settings.MaxPlayers>1 and (query.Region=='ANY' or entry.Region==query.Region)
  and (query.Mode=='Any' or entry.Settings.Mode==query.Mode)
  and (query.Size=='Any' or entry.Settings.Size==query.Size)
  and (query.Modifiers=='Any' or (next(entry.Settings.Modifiers)~=nil)==(query.Modifiers=='On'))
end
function Model.Select(entries,query,now,staleSeconds)
 local result={}
 for _,entry in entries do
  if Model.Matches(entry,query,now,staleSeconds) then
   table.insert(result,entry)
   if #result>=query.Capacity*Model.MaxPages then break end
  end
 end
 return result
end
function Model.Capacity(width,height,cellWidth,cellHeight,paddingX,paddingY,maxCells,vertical)
 if width<=0 or height<=0 or cellWidth<=0 or cellHeight<=0 then return 0 end
 local columns=math.max(0,math.floor((width+paddingX+.001)/(cellWidth+paddingX)))
 local rows=math.max(0,math.floor((height+paddingY+.001)/(cellHeight+paddingY)))
 if maxCells and maxCells>0 then if vertical then rows=math.min(rows,maxCells) else columns=math.min(columns,maxCells) end end
 return math.min(Model.MaxPageSize,columns*rows)
end
function Model.Page(entries,page,capacity)
 if capacity<=0 then return {},1,1 end
 local count=math.max(1,math.min(Model.MaxPages,math.ceil(#entries/capacity)))
 page=math.clamp(page,1,count)
 local result={}
 for i=(page-1)*capacity+1,math.min(page*capacity,#entries) do table.insert(result,entries[i]) end
 return result,page,count
end
return Model
