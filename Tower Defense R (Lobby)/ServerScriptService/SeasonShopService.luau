local Service={}
Service.__index=Service
function Service.new(catalog,getData,saveData,publish)
 return setmetatable({Catalog=catalog,GetData=getData,SaveData=saveData,Publish=publish,
  Busy={},Pending={}},Service)
end
function Service:Status(player)
 local data=self.GetData(player)
 if not data then return nil end
 local owned={}
 for id,item in self.Catalog.Items do
  owned[id]=item.Kind=='Skin' and table.find(data.OwnedSkins or {},item.Skin)~=nil
 end
 return {Balance=data[self.Catalog.CurrencyKey] or 0,Owned=owned,Pending=self.Pending[player]~=nil}
end
function Service:Flush(player)
 if self.Busy[player] then return false end
 self.Busy[player]=true
 local ok,saved=pcall(self.SaveData,player)
 self.Busy[player]=nil
 if ok and saved==true then self.Pending[player]=nil;return true end
 return false
end
function Service:Buy(player,id,token)
 local item=type(id)=='string' and self.Catalog.Items[id]
 if not item or type(token)~='string' or #token<8 or #token>80 then return {Error='Invalid purchase.'} end
 if self.Busy[player] then return {Error='Please wait for your purchase to finish.'} end
 local data=self.GetData(player)
 if not data then return {Error='Player data is still loading.'} end
 -- Only the server chooses price, grant field and unlock name.
 local key=self.Catalog.CurrencyKey
 local balance=data[key] or 0
 if type(balance)~='number' or balance~=balance or math.abs(balance)==math.huge or balance<0 then return {Error='Currency data is unavailable.'} end
 data.SeasonShopReceipts=data.SeasonShopReceipts or {}
 for _,receipt in data.SeasonShopReceipts do
  if receipt.Token==token then
   if receipt.Item~=id then return {Error='Invalid purchase receipt.'} end
   local saved=not self.Pending[player] or self:Flush(player)
   return {Success=saved,Pending=not saved,Duplicate=true,State=self:Status(player)}
  end
 end
 if self.Pending[player] then return {Error='Your previous purchase is still saving. Please wait.',State=self:Status(player)} end
 if item.Kind=='Skin' and table.find(data.OwnedSkins or {},item.Skin) then return {Error='You already own this skin.',State=self:Status(player)} end
 if balance<item.Price then return {Error='You need '..tostring(item.Price-balance)..' more CandyCanes to purchase this!',State=self:Status(player)} end
 -- No yielding occurs between balance validation, debit, grant and receipt.
 self.Busy[player]=true
 data[key]=balance-item.Price
 if item.Kind=='Skin' then
  data.OwnedSkins=data.OwnedSkins or {};table.insert(data.OwnedSkins,item.Skin)
 else data[item.Kind]=(data[item.Kind] or 0)+item.Amount end
 table.insert(data.SeasonShopReceipts,{Token=token,Item=id})
 while #data.SeasonShopReceipts>64 do table.remove(data.SeasonShopReceipts,1) end
 self.Pending[player]=true
 local ok,saved=pcall(self.SaveData,player)
 self.Busy[player]=nil
 if ok and saved==true then self.Pending[player]=nil end
 if self.Publish then self.Publish(player,data) end
 local success=ok and saved==true
 return {Success=success,Pending=not success,Error=if success then nil else 'Purchase granted; save pending. Please wait.',State=self:Status(player)}
end
function Service.Start(getData,saveData,publish)
 local Rep=game:GetService('ReplicatedStorage')
 local Players=game:GetService('Players')
 local catalog=require(Rep.GameModules.SeasonShopData)
 local shop=Service.new(catalog,getData,saveData,publish)
 local function remote(name,class)
  local object=Rep:FindFirstChild(name)
  if not object then object=Instance.new(class);object.Name=name;object.Parent=Rep end
  assert(object:IsA(class));return object
 end
 local request=remote('SeasonShopRequest','RemoteFunction')
 local update=remote('SeasonShopState','RemoteEvent')
 local last={}
 request.OnServerInvoke=function(player,action,id,token)
  local now=os.clock()
  if last[player] and now-last[player]<0.4 then return {Error='Please wait a moment.'} end
  last[player]=now
  if action=='Status' then return {State=shop:Status(player)} end
  if action~='Buy' then return {Error='Invalid shop request.'} end
  return shop:Buy(player,id,token)
 end
 Players.PlayerRemoving:Connect(function(player) last[player]=nil;shop.Pending[player]=nil;shop.Busy[player]=nil end)
 -- Only failed saves are retried. Normal browsing and updates never write data.
 task.spawn(function()
  while true do
   task.wait(10)
   for player in shop.Pending do
    if player.Parent and shop:Flush(player) then update:FireClient(player,shop:Status(player)) end
   end
  end
 end)
end
return Service
