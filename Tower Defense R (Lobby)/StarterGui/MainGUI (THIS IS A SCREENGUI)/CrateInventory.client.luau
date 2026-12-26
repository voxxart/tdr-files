local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local Marketplace=game:GetService('MarketplaceService')
local TweenService=game:GetService('TweenService')
local HttpService=game:GetService('HttpService')
local player=Players.LocalPlayer
local gui=script:FindFirstAncestorWhichIsA('ScreenGui') or script.Parent
local modules=Rep:WaitForChild('GameModules')
local definitions=require(modules:WaitForChild('CrateDefinitions'))
local icons=require(modules:WaitForChild('TowerIcons'))
local Preview=require(modules:WaitForChild('CratePreview'))
local Opening=require(modules:WaitForChild('CrateOpening'))
local inventory=gui:WaitForChild('Shop'):WaitForChild('Inventory')
local itemArea=inventory:FindFirstChild('ItemArea') or inventory:WaitForChild('CrateArea')
local itemScroll=itemArea:WaitForChild('ScrollingFrame')
local crateArea=itemScroll:FindFirstChild('Crates') or itemScroll:WaitForChild('CrateArea')
local template=itemScroll:WaitForChild('Template')
local detailTemplate=inventory:WaitForChild('Template')
local skinArea=inventory:WaitForChild('SkinArea')
local skinScroll=skinArea:WaitForChild('ScrollingFrame')
local skinTemplate=skinScroll:FindFirstChild('Template') or skinArea:WaitForChild('Template')
local remotes=Rep:WaitForChild('CrateRemotes')
local request=remotes:WaitForChild('Request')
local updated=remotes:WaitForChild('Updated')
local alive=true
local connections,tiles,skinTiles,previews,hoverTweens={},{},{},{},{}
local detail,claim,claimConnection,snapshot,selected
local viewing,pending,prompt,refreshing=false,false,nil,false
local openTokens={}
local prices={}
local render,refresh
template.Visible=false;detailTemplate.Visible=false;skinTemplate.Visible=false;skinArea.Visible=false
local protection=inventory:FindFirstChild('CurrencyShopProtection');if protection then protection.Visible=false end

local function connect(signal, callback)
	local connection=signal:Connect(callback);table.insert(connections,connection);return connection
end
local function button(object)
	if not object then return nil end
	if object:IsA('GuiButton') then return object end
	local child=object:FindFirstChild('Button')
	return if child and child:IsA('GuiButton') then child else object:FindFirstChildWhichIsA('GuiButton',true)
end
local function text(object, value)
	if object and (object:IsA('TextLabel') or object:IsA('TextButton')) then object.Text=tostring(value) end
end
local function visible(object, value)
	if object and object:IsA('GuiObject') then object.Visible=value end
end
local function icon(object, value)
	if not object or not (object:IsA('ImageLabel') or object:IsA('ImageButton')) then return end
	local id=tostring(value or '')
	if id~='' then object.Image=if id:match('^%d+$') then 'rbxassetid://'..id else id end
end
-- Fetch on this client so Roblox supplies this player's final price, including Plus.
local function productPrice(productId)
 local record=prices[productId]
 if not record or (not record.Pending and os.clock()>=record.Expires) then
  record={Pending=true};prices[productId]=record
  task.spawn(function()
   local ok,info=pcall(Marketplace.GetProductInfoAsync,Marketplace,productId,Enum.InfoType.Product)
   if not alive or prices[productId]~=record then return end
   local price=ok and type(info)=='table' and info.PriceInRobux
   if type(price)=='number' and price>=0 and price<math.huge and price==math.floor(price) then
    record.Price=price;record.Expires=os.clock()+60
   else record.Expires=os.clock()+15 end
   record.Pending=false
   if selected and definitions[selected].ProductId==productId and render then render() end
  end)
 end
 if record.Pending then return 'Loading price...' end
 if record.Price==nil then return 'Price unavailable' end
 local amount=string.format('%.0f',record.Price):reverse():gsub('(%d%d%d)','%1,'):reverse():gsub('^,','')
 return amount
end
local function setSelected(tile, selectedState)
 local stroke=tile:FindFirstChild('UIStroke') or tile:FindFirstChildWhichIsA('UIStroke')
 if not stroke then return end
 for _,effect in stroke:GetChildren() do
  if effect:IsA('UIGradient') or effect:IsA('UIStroke') then
   if effect.Name=='Selected' then effect.Enabled=selectedState
   elseif effect.Name=='Default' or effect.Name=='NotSelected' then effect.Enabled=not selectedState end
  end
 end
end
local function click()
	local sounds=gui:FindFirstChild('Sounds');local sound=sounds and sounds:FindFirstChild('Click')
	if sound and sound:IsA('Sound') then sound:Play() end
end
local function errorMessage(message)
	local info=gui:FindFirstChild('Info');local area=info and info:FindFirstChild('Errors')
	local source=area and area:FindFirstChild('Error')
	if not source then warn(message);return end
	local copy=source:Clone();text(copy:FindFirstChild('Message',true),message);copy.Visible=true;copy.Parent=area
	task.delay(3,function() copy:Destroy() end)
end
local function invoke(action, id, token)
	local ok, response=pcall(request.InvokeServer,request,action,id,token)
	return if ok and type(response)=='table' then response else {Ok=false,Retry=true,Message='Unable to reach the crate server. Please retry.'}
end
local function apply(state)
	if not alive or type(state)~='table' then return end
	if snapshot and state.Version<snapshot.Version then return end
	snapshot=state;if render then render() end
end
local function claimFrame()
	local frame=gui:FindFirstChild('ClaimReward')
	if frame then return frame end
	local playerGui=player:FindFirstChild('PlayerGui')
	for _,name in {'GameGUI','GameGui'} do
		local screen=playerGui and playerGui:FindFirstChild(name)
		frame=screen and screen:FindFirstChild('ClaimReward');if frame then return frame end
	end
	return nil
end
local opening
local function hideClaim() if claim then claim.Visible=false end end
local function showClaim(reward)
	claim=claimFrame()
	if not claim then errorMessage('Unlocked '..reward.Skin..'!');return nil end
	if claimConnection then claimConnection:Disconnect();claimConnection=nil end
	local control=button(claim:FindFirstChild('Claim'))
	if not control then errorMessage('Unlocked '..reward.Skin..'!');return nil end
	claimConnection=control.Activated:Connect(function() click();opening:Finish() end)
	claim.Visible=true
	local preview=claim:FindFirstChild('SkinPreview')
	local name=(preview and preview:FindFirstChild('SkinName')) or claim:FindFirstChild('SkinName',true)
	text(name,reward.Skin);visible(name,true)
	return preview and preview:FindFirstChild('ViewportFrame')
end
opening=Opening.new(gui,showClaim,function()
	hideClaim();if claimConnection then claimConnection:Disconnect();claimConnection=nil end
end,function() if alive then render();refresh() end end)
claim=claimFrame();hideClaim()

local function clearSkins()
	for _, preview in previews do preview:Destroy() end;table.clear(previews)
	for _, tile in skinTiles do tile:Destroy() end;table.clear(skinTiles)
end
local function cleanupDetail()
	if detail then detail:Destroy();detail=nil end
end
local function setControl(frame, enabled)
	local control=button(frame)
	if control then control.Active=enabled;control.Interactable=enabled;control.AutoButtonColor=enabled end
end
local function viewLabel(frame)
	return frame:FindFirstChild('ViewText',true) or frame:FindFirstChild('Text',true) or frame:FindFirstChildWhichIsA('TextLabel',true)
end
local function purchaseOrOpen()
	if pending or prompt or opening.Session or not selected or not snapshot then return end
	local id=selected;local info=snapshot.Crates[id]
	if not info then return end
	local action=if openTokens[id] or (info.Amount>0 and info.CanOpen) then 'Open' else 'Purchase'
	if action=='Purchase' then
		if snapshot.PaidAllowed~=true or not info.CanPurchase then return end
	else
		openTokens[id]=openTokens[id] or HttpService:GenerateGUID(false)
	end
	pending=true;render()
	local response=invoke(action,id,openTokens[id])
	if not alive then return end
	pending=false;apply(response.Snapshot)
	if not response.Ok then
		if action=='Open' and not response.Retry then openTokens[id]=nil end
		errorMessage(response.Message or 'Unable to complete the request.');render();return
	end
	if action=='Open' then
		openTokens[id]=nil
		local ok, started=pcall(opening.Start,opening,id,definitions[id],response.Reward)
		if not ok or not started then
			opening:Finish();errorMessage('Unlocked '..response.Reward.Skin..'!')
		end
	else
		prompt=response.ProductId
		local ok=pcall(Marketplace.PromptProductPurchase,Marketplace,player,prompt)
		if not ok then prompt=nil;errorMessage('Unable to open the purchase prompt.') end
	end
	render()
end

local function createDetail(id)
	cleanupDetail()
	local definition=definitions[id]
	detail=detailTemplate:Clone();detail.Name='CrateDetails';detail.Parent=inventory;detail.Visible=true
	local name=detail:FindFirstChild('Viewport')
	name=name and name:FindFirstChild('Name')
	text(name and name:FindFirstChild('Main'),definition.DisplayName or id)
	local holder=detail:FindFirstChild('Viewport')
	icon(holder and holder:FindFirstChild('Icon'),definition.IconID)
	local controls=detail.Buy.Buttons
	local purchase=button(controls:FindFirstChild('Purchase'))
	local view=button(controls:FindFirstChild('View') or controls:FindFirstChild('ViewContents'))
	if purchase then purchase.Activated:Connect(function() click();purchaseOrOpen() end) end
	if view then view.Activated:Connect(function()
		if pending or prompt or opening.Session then return end
		click();viewing=not viewing;clearSkins();render()
	end) end
end

local function renderSkins(info)
	if not viewing or not info or opening.Session or not inventory.Visible then clearSkins();return end
	for index, reward in info.Rewards do
		local tile=skinTiles[reward.Skin]
		if not tile then
			tile=skinTemplate:Clone();tile.Name=reward.Skin;tile.LayoutOrder=index;tile.Parent=skinScroll;tile.Visible=true
			skinTiles[reward.Skin]=tile
			text(tile:FindFirstChild('TowerName'),reward.Skin)
			visible(tile:FindFirstChild('Money'),false);visible(tile:FindFirstChild('Requirement'),false)
			local data=(icons[reward.Tower] or {})[reward.Skin]
			icon(tile:FindFirstChild('Icon'),data and data.IconID)
			local viewport=tile:FindFirstChild('ViewportFrame')
			local source=Preview.SkinSource(Rep,reward)
			if viewport and source then previews[reward.Skin]=Preview.new(viewport,source,false) end
		end
		text(tile:FindFirstChild('Chance'),string.format('%.4f%% Chance',reward.Chance))
		visible(tile:FindFirstChild('Owned'),reward.Owned)
	end
	visible(skinArea:FindFirstChild('NoSkins'),#info.Rewards==0)
end

render=function()
	if not alive then return end
	for id, tile in tiles do
		local info=snapshot and snapshot.Crates[id]
		text(tile:FindFirstChild('Amount'),info and info.Amount or 0)
		setSelected(tile,selected==id)
	end
	itemArea.Visible=not viewing;skinArea.Visible=viewing
	if not selected then cleanupDetail();clearSkins();return end
	if not detail then createDetail(selected) end
	local definition=definitions[selected]
	local info=snapshot and snapshot.Crates[selected]
	local controls=detail.Buy.Buttons
	local purchase=controls:FindFirstChild('Purchase')
	local view=controls:FindFirstChild('View') or controls:FindFirstChild('ViewContents')
	local hasCrate=info and info.Amount>0
	local retryOpen=openTokens[selected]~=nil
	local restricted=snapshot~=nil and snapshot.PaidAllowed~=true
	local showRestricted=restricted and not (info and info.CanOpen) and not retryOpen
	visible(purchase:FindFirstChild('RestrictedLabel',true),showRestricted)
	visible(purchase:FindFirstChild('RestrictedIcon',true),showRestricted)
	visible(purchase:FindFirstChild('OwnedText',true),not showRestricted and (hasCrate or retryOpen))
	visible(purchase:FindFirstChild('PurchaseText',true),not showRestricted and not hasCrate and not retryOpen)
	visible(purchase:FindFirstChild('PurchaseIcon',true),not showRestricted and not hasCrate and not retryOpen)
	local status=if not info then 'Loading...' elseif info.Remaining==0 then 'Completed' elseif hasCrate then (if info.CanOpen then 'Open' else 'Unavailable') elseif info.CanPurchase then productPrice(definition.ProductId) else 'Unavailable'
	if openTokens[selected] then status='Retry Opening' end
	text(purchase:FindFirstChild('OwnedText',true),status)
	text(purchase:FindFirstChild('PurchaseText',true),status)
	text(viewLabel(view),if viewing then 'Back' else 'View')
	text(detail.Buy:FindFirstChild('Description'),(definition.Description or '')..(if viewing then '\nEqual odds among unowned skins, displayed to four decimal places. Owned skins cannot drop.' else ''))
	setControl(purchase,not pending and not prompt and not opening.Session and info~=nil and (info.CanOpen or (not restricted and info.CanPurchase) or retryOpen))
	setControl(view,not pending and not prompt and not opening.Session)
	renderSkins(info)
end

refresh=function()
	if not alive or refreshing or pending then return end
	refreshing=true
	task.spawn(function()
		for attempt=1,5 do
			if not alive then break end
			local response=invoke('Snapshot')
			if response.Ok then apply(response.Snapshot);break end
			if attempt<5 then task.wait(1) end
		end
		refreshing=false
	end)
end

local sorted={}
for id in definitions do table.insert(sorted,id) end
table.sort(sorted,function(a,b)
	local left,right=definitions[a].LayoutOrder or 0,definitions[b].LayoutOrder or 0
	return if left==right then a<b else left<right
end)
for index,id in sorted do
	local definition=definitions[id]
	local tile=template:Clone();tile.Name=id;tile.LayoutOrder=index
	text(tile:FindFirstChild('TowerName'),definition.DisplayName or id)
	text(tile:FindFirstChild('Amount'),0);icon(tile:FindFirstChild('Icon'),definition.IconID)
	for _,name in {'Requirement','Requirement2','Money','Status'} do visible(tile:FindFirstChild(name),false) end
	tile.Parent=crateArea;tile.Visible=true;tiles[id]=tile
	local scale=tile:FindFirstChildWhichIsA('UIScale')
	local base=scale and scale.Scale or 1
	local function hover(factor)
		if not scale then return end
		if hoverTweens[id] then hoverTweens[id]:Cancel() end
		local tween=TweenService:Create(scale,TweenInfo.new(.12,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Scale=base*factor})
		hoverTweens[id]=tween;tween:Play()
	end
	connect(tile.MouseEnter,function() hover(1.025) end)
	connect(tile.MouseLeave,function() hover(1) end)
	local control=button(tile)
	if control then connect(control.Activated,function()
		if pending or prompt or opening.Session then return end
		click();if selected~=id then cleanupDetail();clearSkins() end
		selected=id;viewing=false;render()
	end) end
end
connect(player:GetPropertyChangedSignal('HasRobloxSubscription'),function()
	table.clear(prices);render()
end)
connect(updated.OnClientEvent,apply)
connect(Rep:WaitForChild('Refresh').OnClientEvent,refresh)
connect(inventory:GetPropertyChangedSignal('Visible'),function()
	if inventory.Visible then render();refresh() else clearSkins() end
end)
connect(Marketplace.PromptProductPurchaseFinished,function(userId,productId)
	if userId==player.UserId and prompt==productId then prompt=nil;render();refresh() end
end)
connect(player.CharacterRemoving,function() opening:Finish() end)
connect(script.Destroying,function()
	alive=false;table.clear(prices);opening:Finish();hideClaim()
	if claimConnection then claimConnection:Disconnect() end
	for _, connection in connections do connection:Disconnect() end
	for _, tween in hoverTweens do tween:Cancel() end
	clearSkins();cleanupDetail();for _,tile in tiles do tile:Destroy() end
end)
render();refresh()
