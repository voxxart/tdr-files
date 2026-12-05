local Rep=game:GetService('ReplicatedStorage')
local Http=game:GetService('HttpService')
local gui=script:FindFirstAncestorWhichIsA('ScreenGui') or script.Parent
local menu=gui:WaitForChild('SeasonShop')
local area=menu:WaitForChild('Main'):WaitForChild('TowerArea')
local catalog=require(Rep:WaitForChild('GameModules'):WaitForChild('SeasonShopData'))
local request=Rep:WaitForChild('SeasonShopRequest')
local update=Rep:WaitForChild('SeasonShopState')
local connections,buttons,tokens={},{},{}
local alive,busy=true,false
local state
local function connect(signal,fn) local c=signal:Connect(fn);table.insert(connections,c);return c end
local function comma(value)
 return tostring(math.floor(value)):reverse():gsub('(%d%d%d)','%1,'):reverse():gsub('^,','')
end
local function sound(name)
 local sounds=gui:FindFirstChild('Sounds');local object=sounds and sounds:FindFirstChild(name)
 if object and object:IsA('Sound') then object:Play() end
end
local function showError(text)
 sound('Error')
 local info=gui:FindFirstChild('Info');local errors=info and info:FindFirstChild('Errors')
 local template=errors and errors:FindFirstChild('Error')
 if template then
  local copy=template:Clone();local label=copy:FindFirstChild('Message',true)
  if label and label:IsA('TextLabel') then label.Text=text end
  copy.Visible=true;copy.Parent=errors
  game:GetService('Debris'):AddItem(copy,3)
 else warn('SeasonShop: '..text) end
end
local function render()
 for id,record in buttons do
  local item=catalog.Items[id]
  local owned=state and state.Owned and state.Owned[id]==true and item.Kind=='Skin'
  record.Button.Active=state~=nil and not busy and not state.Pending and not owned
  record.Button.Interactable=record.Button.Active
  if record.Card:IsA('GuiButton') then record.Card.Interactable=not owned end
  for _,object in record.Card:GetDescendants() do
   if object:IsA('UIGradient') then
    if object.Name=='Owned' then object.Enabled=owned==true
    elseif object.Name=='Sale' then object.Enabled=not owned end
   end
  end
  local label=record.Button:FindFirstChild('GemUpgradeName',true)
  if label and label:IsA('TextLabel') then label.Text=if owned then 'Owned' else comma(item.Price) end
 end
end
local function status()
 if busy or not alive then return end
 busy=true
 local ok,result=pcall(request.InvokeServer,request,'Status')
 busy=false
 if not alive then return end
 if ok and type(result)=='table' and result.State then state=result.State end
 render()
end
for id in catalog.Items do
 local card=area:FindFirstChild(id)
 local buy=card and card:FindFirstChild('Buy')
 local button=buy and buy:FindFirstChild('Button')
 if button and button:IsA('GuiButton') then
  buttons[id]={Card=card,Button=button}
  connect(button.Activated,function()
   if busy or not state or state.Pending or (state.Owned[id] and catalog.Items[id].Kind=='Skin') then return end
   busy=true;render()
   tokens[id]=tokens[id] or Http:GenerateGUID(false)
   local ok,result=pcall(request.InvokeServer,request,'Buy',id,tokens[id])
   busy=false
   if not alive then return end
   if ok and type(result)=='table' then
    if result.State then state=result.State end
    if result.Success then tokens[id]=nil;if not result.Duplicate then sound('PurchasedSuccessful') end
    elseif result.Error then showError(result.Error) end
   else showError('Unable to confirm purchase. Please retry.') end
   render()
  end)
 else warn('SeasonShop: expected '..id..'.Buy.Button under Main.TowerArea') end
end
connect(menu:GetPropertyChangedSignal('Visible'),function() if menu.Visible then task.spawn(status) end end)
connect(update.OnClientEvent,function(nextState) if alive then state=nextState;render() end end)
render();task.spawn(status)
-- Reads only while open; purchases and retries remain server-owned.
local worker=task.spawn(function()
 while alive do task.wait(5);if alive and menu.Visible then status() end end
end)
script.Destroying:Connect(function()
 alive=false;task.cancel(worker)
 for _,c in connections do c:Disconnect() end
end)
-- Existing ShopSystem handles opening SeasonShop and Main.Close.
