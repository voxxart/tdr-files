local Memory=game:GetService('MemoryStoreService')
local Localization=game:GetService('LocalizationService')
local Rep=game:GetService('ReplicatedStorage')
local Rules=require(Rep.GameModules.MatchmakingConfig)
local Model=require(Rep.GameModules.MatchmakingBrowserModel)
local Regions=require(script.Parent.Regions)
local Browser={};Browser.__index=Browser
function Browser.new()
 return setmetatable({Stores={},Cache={},Countries={},RegionLoading={},Loading={}},Browser)
end
function Browser:Region(player)
 while self.RegionLoading[player] do task.wait(.05) end
 if self.Countries[player] then return self.Countries[player] end
 self.RegionLoading[player]=true
 local ok,country=pcall(Localization.GetCountryRegionForPlayerAsync,Localization,player)
 local region=Regions.FromCountry(if ok then country else nil)
 self.RegionLoading[player]=nil
 if player.Parent then self.Countries[player]=region;player:SetAttribute('MatchmakingRegion',region) end
 return region
end
function Browser:Forget(player) self.Countries[player]=nil end
function Browser:Store(region)
 if not self.Stores[region] then self.Stores[region]=Memory:GetSortedMap(Rules.StoreName..'_Public_'..region) end
 return self.Stores[region]
end
function Browser:Publish(record)
 if record.Settings.Visibility~='Public' or record.Settings.MaxPlayers<=1 then return end
 local now=os.time();local host
 for _,member in record.Members do if member.UserId==record.HostId then host=member;break end end
 local region=record.Region or 'ANY'
 local entry={Id=record.Id,Name=record.Name or (host and host.Name) or 'Lobby',Region=region,
  Settings=record.Settings,Count=#record.Members,Created=record.Created,HostSeen=host and host.LastSeen or 0,
  Version=record.Version,Active=Model.Eligible(record,now,Rules.StaleSeconds)}
 local stores={ANY=true};stores[region]=true
 for key in stores do
  self:Store(key):UpdateAsync(record.Id,function(old,sortKey)
   if old and (old.Version>entry.Version or (old.Version==entry.Version and old.HostSeen>entry.HostSeen)) then return old,sortKey end
   -- Tombstones sort after active rows and stop delayed updates resurrecting closed parties.
   return entry,if entry.Active then entry.Created else 1000000000000+now
  end,Rules.LeaseSeconds)
  self.Cache[key]=nil
 end
end
function Browser:List(player,input)
 local ownRegion=self:Region(player)
 local query,message=Model.Query(input,ownRegion)
 if not query then return {Error=message} end
 local key=query.Region
 while self.Loading[key] do task.wait(.05) end
 self.Loading[key]=true
 local ok,result=pcall(function()
  local cache=self.Cache[key]
  if not cache or os.clock()-cache.Time>=Model.RefreshSeconds then cache={Time=os.clock(),Entries={},Complete=false};self.Cache[key]=cache end
  local selected=Model.Select(cache.Entries,query,os.time(),Rules.StaleSeconds)
  -- Regional scans are shared by all local viewers and bounded to 500 candidates.
  while #selected<query.Capacity*Model.MaxPages and not cache.Complete and #cache.Entries<500 do
   local rows=self:Store(key):GetRangeAsync(Enum.SortDirection.Ascending,100,cache.Cursor)
   if #rows<100 then cache.Complete=true end
   for _,row in rows do
    local entry=row.value
    if not entry.Active then cache.Complete=true;break end
    table.insert(cache.Entries,entry)
   end
   local last=rows[#rows]
   if last then cache.Cursor={key=last.key,sortKey=last.sortKey} end
   selected=Model.Select(cache.Entries,query,os.time(),Rules.StaleSeconds)
  end
  return {Entries=selected,Region=ownRegion,FilterRegion=query.Region}
 end)
 self.Loading[key]=nil
 if not ok then warn('Lobby directory read failed: '..tostring(result));return {Error='Unable to load lobbies. Please try again.'} end
 return result
end
return Browser
