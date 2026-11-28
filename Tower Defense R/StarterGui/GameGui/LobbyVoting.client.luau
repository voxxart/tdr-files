-- VoteMenu owns map/modifier presentation; all choices/readiness are server-confirmed.
local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local TweenService=game:GetService('TweenService')
local player=Players.LocalPlayer
local gui=script:FindFirstAncestorWhichIsA('ScreenGui') or script.Parent.Parent
local menu=gui:WaitForChild('VoteMenu')
local mapPage=menu:WaitForChild('MapFrame')
local modifierPage=menu:WaitForChild('ModifierFrame')
local template=menu:WaitForChild('VoteTemplate')
local readyArea=menu:WaitForChild('ReadyUp')
local readyButton=readyArea.TextArea:WaitForChild('Button')
local textArea=readyArea:WaitForChild('TextArea')
local readyLabel=textArea:WaitForChild('TextLabel')
local menus=menu:WaitForChild('Menus')
local events=Rep:WaitForChild('Events')
local update=events:WaitForChild('LobbyVoteState')
local readyRemote=events:WaitForChild('LobbyVoteReady')
local snapshot=events:WaitForChild('LobbyVoteSnapshot')
local colors={Color3.fromRGB(255,0,0),Color3.fromRGB(0,255,255),Color3.fromRGB(0,255,0),Color3.fromRGB(255,0,0)}
local connections={}
local markers={Map={},Modifier={}}
local selections={}
local thumbnails,loading={},{}
local random=Random.new()
local alive=true
local active=false
local currentPage='Map'
local received=false
local function connect(signal,callback)
	local connection=signal:Connect(callback);table.insert(connections,connection);return connection
end
local function showPage(page)
	currentPage=page
	mapPage.Visible=page=='Map';modifierPage.Visible=page=='Modifier'
end
local function place(record)
	if not record.Image.Parent then return end
	local size=record.Card.AbsoluteSize
	local imageSize=record.Image.AbsoluteSize
	if size.X<=0 or size.Y<=0 then return end
	local fit=math.min(1,size.X/math.max(1,imageSize.X),size.Y/math.max(1,imageSize.Y))
	if fit<0.999 then
		local authored=record.Image.Size
		record.Image.Size=UDim2.new(authored.X.Scale*fit,authored.X.Offset*fit,authored.Y.Scale*fit,authored.Y.Offset*fit)
		imageSize=record.Image.AbsoluteSize
	end
	-- Offsets are normalized to the card so scrolling/resizing cannot move heads outside it.
	record.Image.Position=UDim2.fromScale(record.X*math.max(0,1-imageSize.X/size.X),record.Y*math.max(0,1-imageSize.Y/size.Y))
end
local function destroyMarker(record)
	if record.SizeConnection then record.SizeConnection:Disconnect() end
	if record.CardConnection then record.CardConnection:Disconnect() end
	record.Image:Destroy()
end
local function requestThumbnail(id)
	if thumbnails[id] or loading[id] then return end
	loading[id]=true
	task.spawn(function()
		local ok,image=pcall(Players.GetUserThumbnailAsync,Players,id,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size100x100)
		loading[id]=nil
		if not alive or not ok then return end
		thumbnails[id]=image
		for _,page in markers do
			local record=page[id]
			if record and record.Image.Parent then record.Image.Image=image end
		end
	end)
end
local function highlight(page,card)
 local old=selections[page]
 if old and old.Card==card and old.Indicator.Parent then return end
 if old then old.Indicator:Destroy();selections[page]=nil end
 if not card then return end
 local button=card:FindFirstChild('Vote')
 if not button then return end
 -- Keep the selection stroke on its own object: authored hover strokes on
 -- the button must not replace or fade the persistent voted indicator.
 local indicator=Instance.new('Frame')
 indicator.Name='LocalVoteSelection'
 indicator.BackgroundTransparency=1;indicator.BorderSizePixel=0
 indicator.Active=false;indicator.Selectable=false
 indicator.Position=UDim2.fromOffset(2,2);indicator.Size=UDim2.new(1,-4,1,-4)
 indicator.ZIndex=button.ZIndex+1
 local corner=button:FindFirstChildWhichIsA('UICorner')
 if corner then corner:Clone().Parent=indicator end
 local stroke=Instance.new('UIStroke')
 stroke.Name='SelectionStroke';stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
 stroke.Color=Color3.fromRGB(255,255,255);stroke.Thickness=4;stroke.Transparency=0
 stroke.Parent=indicator
 indicator.Parent=button
 selections[page]={Card=card,Indicator=indicator}
 TweenService:Create(stroke,TweenInfo.new(.25,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Thickness=2}):Play()
end
local function renderBallot(page,container,ballot,order)
	local wanted={}
	local selected
 local placed=false
	for name,ids in ballot do
		local card=container:FindFirstChild(name)
		if card and card:IsA('GuiObject') then
			for _,id in ids do
				wanted[id]=card
				if id==player.UserId then selected=card end
				local record=markers[page][id]
				if record and record.Card~=card then destroyMarker(record);markers[page][id]=nil;record=nil end
				if not record then
					local image=template:Clone()
					image.Name='PlayerVote_'..id;image.AnchorPoint=Vector2.zero;image.Visible=true
					image.Image=thumbnails[id] or ('rbxthumb://type=AvatarHeadShot&id='..id..'&w=100&h=100')
					image.Parent=card
     record={Image=image,Card=card,X=0.3+0.4*random:NextNumber(),Y=0.3+0.4*random:NextNumber()}
     placed=true
					markers[page][id]=record
					record.SizeConnection=image:GetPropertyChangedSignal('AbsoluteSize'):Connect(function() place(record) end)
					record.CardConnection=card:GetPropertyChangedSignal('AbsoluteSize'):Connect(function() place(record) end)
					local scale=image:FindFirstChildWhichIsA('UIScale')
					if not scale then scale=Instance.new('UIScale');scale.Parent=image end
					local resting=scale.Scale
					scale.Scale=0
					TweenService:Create(scale,TweenInfo.new(.22,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Scale=resting}):Play()
					place(record)
					requestThumbnail(id)
				end
				local color=colors[((order[tostring(id)] or 1)-1)%#colors+1]
				for _,object in record.Image:GetDescendants() do if object:IsA('UIStroke') then object.Color=color end end
			end
		end
	end
	for id,record in markers[page] do if not wanted[id] then destroyMarker(record);markers[page][id]=nil end end
	highlight(page,selected)
 return placed
end
local function render(state)
	if not alive or type(state)~='table' then return end
 local initial=not received
	received=true
	local opening=state.Active and not active
	active=state.Active==true
	menu.Visible=active
	if opening then showPage('Map') end
	if not active then
		for _,page in markers do for id,record in page do destroyMarker(record);page[id]=nil end end
		highlight('Map',nil);highlight('Modifier',nil)
		return
	end
 local mapPlaced=renderBallot('Map',mapPage,state.Maps or {},state.Order or {})
 local modifierPlaced=renderBallot('Modifier',modifierPage,state.Modifiers or {},state.Order or {})
 if not initial and (mapPlaced or modifierPlaced) then
  local sounds=gui:FindFirstChild('Sounds')
  local sound=sounds and sounds:FindFirstChild('Vote')
  if sound and sound:IsA('Sound') then sound:Play() end
 end
	local ready=state.Ready and state.Ready[tostring(player.UserId)]==true
	readyLabel.Text='Ready Up ('..tostring(state.ReadyCount or 0)..' / '..tostring(state.PlayerCount or 0)..')'
	readyButton.Active=not ready;readyButton.Interactable=not ready
	for _,object in textArea:GetDescendants() do
		if object:IsA('UIGradient') then
			if object.Name=='Ready' then object.Enabled=ready elseif object.Name=='Default' then object.Enabled=not ready end
		end
	end
	local timer=menu:FindFirstChild('Timer',true)
	if timer and (timer:IsA('TextLabel') or timer:IsA('TextButton')) then
		local seconds=state.Remaining or 0
		timer.Text=string.format('%02d:%02d',math.floor(seconds/60),seconds%60)
	end
end
local function bindPage(container,remoteName)
	local function bind(card)
		if not card:IsA('GuiObject') then return end
		local button=card:FindFirstChild('Vote')
		if button and button:IsA('GuiButton') then
			connect(button.Activated,function() if active then events[remoteName]:FireServer(card.Name) end end)
		end
	end
	for _,card in container:GetChildren() do bind(card) end
	connect(container.ChildAdded,bind)
end
-- The retired controls may remain in Studio temporarily, but have no handlers.
for _,name in {'Voting','ModifierVoting','GameSelectionControls'} do
	local old=gui:FindFirstChild(name);if old and old:IsA('GuiObject') then old.Visible=false end
end
template.Visible=false;menu.Visible=false;showPage('Map')
bindPage(mapPage,'VoteForMap');bindPage(modifierPage,'VoteForModifier')
connect(menus:WaitForChild('MapVoting'):WaitForChild('Button').Activated,function() showPage('Map') end)
connect(menus:WaitForChild('ModifierVoting'):WaitForChild('Button').Activated,function() showPage('Modifier') end)
connect(readyButton.Activated,function() if active then readyRemote:FireServer() end end)
connect(update.OnClientEvent,render)
script.Destroying:Connect(function()
	alive=false
	for _,connection in connections do connection:Disconnect() end
	for _,page in markers do for _,record in page do destroyMarker(record) end end
	highlight('Map',nil);highlight('Modifier',nil)
end)
task.spawn(function()
	local ok,state=pcall(snapshot.InvokeServer,snapshot)
	if ok and not received then render(state) end
end)
