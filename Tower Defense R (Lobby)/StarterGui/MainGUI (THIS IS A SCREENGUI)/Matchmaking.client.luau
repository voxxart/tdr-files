-- Presentation only. The party service owns membership, permissions and launch settings.
local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local player=Players.LocalPlayer
local gui=script:FindFirstAncestorWhichIsA('ScreenGui') or script.Parent
local root=gui:WaitForChild('Matchmaking')
local home=root:WaitForChild('SelectionScreen')
local create=root:WaitForChild('MatchmakingMenu')
local view=root:WaitForChild('LobbyView')
local viewer=root:FindFirstChild('LobbyViewer')
local selection=create:WaitForChild('Selection')
local rules=require(Rep:WaitForChild('GameModules'):WaitForChild('MatchmakingConfig'))
local maps=require(Rep:WaitForChild('MapIndex'))
local request=Rep:WaitForChild('MatchmakingRequest')
local updates=Rep:WaitForChild('MatchmakingState')
local profileCard=gui:FindFirstChild('ProfileCard') or gui:FindFirstChild('PlayerProfileCard')
while not profileCard do
 local added=gui.ChildAdded:Wait()
 if added.Name=='ProfileCard' or added.Name=='PlayerProfileCard' then profileCard=added end
end
local profileOpen=gui:FindFirstChild('OpenMatchmakingProfile') or Instance.new('BindableEvent')
profileOpen.Name='OpenMatchmakingProfile';profileOpen.Parent=gui
local lobby,busy,settings
local closedVersions,closedOrder={},{}
local browser
local noticeController
local codeVisible=false
local slots={}
local slotsArea=view:WaitForChild('PlayerArea')
local template=slotsArea:WaitForChild('Template');template.Visible=false
local positions={UDim2.fromScale(0,.05),UDim2.fromScale(.52,.05),UDim2.fromScale(0,.5),UDim2.fromScale(.52,.5)}
local thumbnails={}
local restoreProfile=false
local connections={}
local function connect(signal,fn) local c=signal:Connect(fn);table.insert(connections,c);return c end
local function child(object,name) return object and object:FindFirstChild(name) end
local function button(object)
 if not object then return end
 if object:IsA('GuiButton') then return object end
 return object:FindFirstChild('Button') or object:FindFirstChildWhichIsA('GuiButton',true)
end
local function text(object,value)
 if not object then return end
 if object:IsA('TextLabel') or object:IsA('TextButton') then object.Text=value;return end
 local label=object:FindFirstChild('Text') or object:FindFirstChildWhichIsA('TextLabel',true)
 if label then label.Text=value end
end
local function errorMessage(message)
 local area=child(child(gui,'Info'),'Errors')
 local source=child(area,'Error')
 if source then
  local copy=source:Clone();text(child(copy,'Message'),message);copy.Visible=true;copy.Parent=area
  task.delay(3,function() copy:Destroy() end)
 else warn(message) end
 local sound=child(child(gui,'Sounds'),'Error');if sound then sound:Play() end
end
local function kickMessage(message)
 local area=gui:FindFirstChild('Messages')
 if not area then errorMessage(message);return end
 local source=area:FindFirstChild('Error') or area:FindFirstChild('Message') or area:FindFirstChild('Template')
 local copy
 if source and source:IsA('GuiObject') then
  copy=source:Clone();text(copy,message)
  for _,label in copy:GetDescendants() do
   if label:IsA('TextLabel') then label.Text=message end
  end
 else
  copy=Instance.new('TextLabel');copy.Name='MatchmakingError';copy.Size=UDim2.new(1,0,0,36)
  copy.BackgroundTransparency=1;copy.TextColor3=Color3.fromRGB(255,80,80);copy.Font=Enum.Font.GothamBold
  copy.TextScaled=true;copy.TextWrapped=true;copy.Text=message
 end
 copy.Visible=true;copy.Parent=area;area.Visible=true
 local sound=child(child(gui,'Sounds'),'Error');if sound then sound:Play() end
 task.delay(4,function() copy:Destroy() end)
end
local function page(target)
 for _,frame in {home,create,view} do frame.Visible=frame==target end
 if viewer then viewer.Visible=viewer==target end
 selection.Visible=false
end
local function mark(object,selected)
 local stroke=object:FindFirstChild('MatchmakingSelection')
 if not stroke then stroke=Instance.new('UIStroke');stroke.Name='MatchmakingSelection';stroke.Thickness=2;stroke.Color=Color3.fromRGB(255,255,255);stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;stroke.Parent=object end
 stroke.Enabled=selected
end
-- Studio cards use both compact IDs and display names. Resolve them once when binding.
local function normalize(name)
 return string.lower(name):gsub('[%W_]','')
end
local function lookup(definitions)
 local result={}
 for id,definition in definitions do
  result[normalize(id)]=id
  if type(definition)=='table' and definition.Name then result[normalize(definition.Name)]=id end
 end
 return result
end
local sizeIds=lookup(rules.Sizes)
sizeIds.squads='Squad';sizeIds.sqaud='Squad';sizeIds.sqauds='Squad'
local settingIds={Size=sizeIds,Mode=lookup(rules.Modes),Visibility=lookup({Public=true,Private=true})}
local modifierIds=lookup(rules.Modifiers)
modifierIds.none='None'
local function collectChoices(container,ids)
 local choices,byOption={},{}
 for _,control in container:GetDescendants() do
  if not control:IsA('GuiButton') then continue end
  local name=normalize(control.Name)
  local score=if name=='vote' then 3 elseif name=='button' then 2 elseif ids[name] then 1 else 0
  if score==0 then continue end
  local option=control
  while option and option~=container do
   local id=ids[normalize(option.Name)]
   if id then
    local existing=byOption[option]
    if not existing then
     local check=option:FindFirstChild('Check')
     existing={Option=option,Button=control,Id=id,Score=score,
      Check=if check and check:IsA('ImageLabel') then check else nil}
     byOption[option]=existing;table.insert(choices,existing)
    elseif score>existing.Score then existing.Button=control;existing.Score=score end
    break
   end
   option=option.Parent
  end
 end
 return choices
end
local settingChoices={}
for category,key in {Visibility='Visibility',MaxPlayers='Size',Gamemode='Mode'} do
 settingChoices[key]=collectChoices(create.Settings[category].Options,settingIds[key])
end
local mapChoices=collectChoices(selection.MapFrame,lookup(maps.Maps))
local modifierChoices=collectChoices(selection.ModifierFrame,modifierIds)
local function setDifficulty(label,difficulty,display)
 text(label,display or difficulty)
 if label then for _,gradient in label:GetDescendants() do
  if gradient:IsA('UIGradient') then gradient.Enabled=gradient.Name==difficulty or gradient.Name==difficulty:gsub(' ','') end
 end end
end
local function mapInfo(area,current)
 local data=maps.Maps[current.Map]
 if not data then return end
 local image=child(area,'MapImage');if image then image.Image=data.Image end
 text(child(area,'MapName'),current.Map)
 setDifficulty(child(area,'Difficulty'),data.Difficulty)
 text(child(area,'Gamemode'),current.Mode)
 text(child(area,'RewardMultiplier') or child(area,'RewardMutliplier'),string.format('%gx Rewards',rules.Reward(current,maps)))
 local modifiers=child(area,'Modifiers')
 if modifiers then for _,option in modifiers:GetChildren() do
  if option:IsA('GuiObject') then local id=modifierIds[normalize(option.Name)];option.Visible=id~=nil and current.Modifiers[id]==true end
 end end
end
local function renderCreation()
 local partySize=gui:GetAttribute('PartySize') or 1
 if (rules.Sizes[settings.Size] or 0)<partySize then
  for _,id in {'Solo','Duo','Trio','Squad'} do if rules.Sizes[id]>=partySize then settings.Size=id;break end end
 end
 for key,choices in settingChoices do
  for _,choice in choices do
   mark(choice.Option,settings[key]==choice.Id)
   if key=='Size' then
    choice.Button.Active=(rules.Sizes[choice.Id] or 0)>=partySize
    choice.Button.AutoButtonColor=choice.Button.Active
   end
  end
 end
 mapInfo(create.MapInfo,settings)
 for _,mapChoice in mapChoices do
  if mapChoice.Check then mapChoice.Check.Visible=settings.Map==mapChoice.Id end
 end
 for _,choice in modifierChoices do
  local selected=if choice.Id=='None' then next(settings.Modifiers)==nil else settings.Modifiers[choice.Id]==true
  mark(choice.Option,selected)
  if choice.Check then choice.Check.Visible=selected end
 end
end
local function reset()
 settings={Visibility='Public',Size='Squad',Mode='Normal',Map=maps.MapNames[1],Modifiers={}}
 renderCreation()
end
local renderLobby
local function clearSlots()
 for _,entry in slots do
  for _,connection in entry.Connections or {} do connection:Disconnect() end
  entry.Frame:Destroy()
 end
 table.clear(slots)
end
local function rememberClosed(id,version)
 if not id or (closedVersions[id] or -1)>=version then return end
 closedVersions[id]=version;table.insert(closedOrder,{Id=id,Version=version})
 if #closedOrder>64 then
  local oldest=table.remove(closedOrder,1)
  if closedVersions[oldest.Id]==oldest.Version then closedVersions[oldest.Id]=nil end
 end
end
local function apply(result)
 if not result then return end
 if result.Error then errorMessage(result.Error) end
 if result.Closed then
  local id=result.Id or (lobby and lobby.Id)
  local version=result.Version or (lobby and lobby.Id==id and lobby.Version) or closedVersions[id] or 0
  rememberClosed(id,version)
  if (not lobby or not id or lobby.Id==id) and not (lobby and lobby.Version>version) then
   lobby=nil;codeVisible=false;clearSlots();page(home)
   if noticeController then noticeController:Update(nil) end
   if result.Kicked then
    restoreProfile=false;profileCard.Visible=false;root.Visible=false
    kickMessage('You were kicked from the lobby.')
   end
  end
 end
 if result.Lobby then
  local incoming=result.Lobby
  if incoming.Version<=(closedVersions[incoming.Id] or -1)
   or (lobby and lobby.Id==incoming.Id and lobby.Version>incoming.Version) then return end
  local entering=not lobby or lobby.Id~=incoming.Id
  -- Commit membership before visibility callbacks run or the browser destroys its cards.
  lobby=incoming
  if entering then
   codeVisible=false;restoreProfile=false;clearSlots()
   if result.Passive then root.Visible=false
   else
    profileCard.Visible=false
    local partyMenu=gui:FindFirstChild('PartyMenu');if partyMenu then partyMenu.Visible=false end
    root.Visible=true
   end
   page(view)
   if browser then browser:Reset() end
  end
  renderLobby();page(view)
 end
end
local function invoke(action,arg)
 if busy then return end
 busy=true
 local ok,result=pcall(request.InvokeServer,request,action,arg)
 busy=false
 if ok then apply(result);return result end
 errorMessage('Matchmaking is unavailable. Please try again.')
end
local function thumbnail(id,icon)
 if thumbnails[id] then icon.Image=thumbnails[id];return end
 icon.Image='rbxthumb://type=AvatarHeadShot&id='..tostring(id)..'&w=150&h=150'
 task.spawn(function()
  local ok,url=pcall(Players.GetUserThumbnailAsync,Players,id,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size150x150)
  if ok then thumbnails[id]=url;if icon.Parent and icon:GetAttribute('MemberUserId')==id then icon.Image=url end end
 end)
end
local function createSlot(index)
 local slot=template:Clone();slot.Name='Player'..index;slot.Position=positions[index];slot.Visible=true;slot.Parent=slotsArea
 local defaults={}
 local slotConnections={}
 local function slotConnect(signal,fn)
  local connection=signal:Connect(fn);table.insert(slotConnections,connection);return connection
 end
 for _,object in slot:GetDescendants() do if object:IsA('GuiObject') then defaults[object]=object.Visible end end
 local icon=slot:WaitForChild('PlayerIcon')
 local kick=icon:FindFirstChild('Close')
 local load=button(slot:FindFirstChild('Loadout') or slot:FindFirstChild('LoadoutButton'))
 if kick then
  kick.Visible=false
  slotConnect(icon.MouseEnter,function() kick.Visible=lobby~=nil and lobby.HostId==player.UserId and slot:GetAttribute('MemberUserId')~=nil and slot:GetAttribute('MemberUserId')~=player.UserId and lobby.Status=='Open' end)
  slotConnect(icon.MouseLeave,function() kick.Visible=false end)
  slotConnect(kick.Activated,function() local id=slot:GetAttribute('MemberUserId');if id then invoke('Kick',id) end end)
 end
 if load then slotConnect(load.Activated,function()
  local id=slot:GetAttribute('MemberUserId');if not id or not lobby then return end
  for _,member in lobby.Members do if member.UserId==id then
   restoreProfile=true;root.Visible=false;profileOpen:Fire(member);break
  end end
 end) end
 return {Frame=slot,Defaults=defaults,Icon=icon,Kick=kick,Connections=slotConnections}
end
renderLobby=function()
 if not lobby then return end
 mapInfo(view.MapInfo,lobby.Settings)
 local host=lobby.HostId==player.UserId
 local start=button(view.Options.Start);start.Visible=host;start.Active=host and lobby.Status=='Open'
 local leave=button(view.Options.Leave);leave.Active=lobby.Status=='Open'
 for index=1,4 do
  if index<=lobby.Settings.MaxPlayers and not slots[index] then slots[index]=createSlot(index) end
  local entry=slots[index]
  if entry then
   entry.Frame.Visible=index<=lobby.Settings.MaxPlayers
   local member=lobby.Members[index]
   entry.Frame:SetAttribute('MemberUserId',member and member.UserId)
   for object,visible in entry.Defaults do
    object.Visible=visible and (member~=nil or object:IsDescendantOf(entry.Frame.MissingPlayers))
   end
   entry.Frame.MissingPlayers.Visible=member==nil
   if entry.Kick then entry.Kick.Visible=false end
   if member then
    text(entry.Frame:FindFirstChild('Lvl'),'Lvl. '..tostring(member.Level))
    text(entry.Frame:FindFirstChild('PlayerName'),member.DisplayName..(if member.UserId==lobby.HostId then ' (Host)' else ''))
    entry.Icon:SetAttribute('MemberUserId',member.UserId);thumbnail(member.UserId,entry.Icon)
    local stroke=entry.Icon:FindFirstChildWhichIsA('UIStroke')
    if stroke then local color=member.Color;stroke.Color=if member.UserId==lobby.HostId then Color3.fromRGB(255,255,0) else Color3.fromRGB(color[1],color[2],color[3]) end
   end
  end
 end
 local code=view:FindFirstChild('PrivateLobbyCode')
 if code then
  code.Visible=lobby.Settings.Visibility=='Private'
  text(child(code,'CodeArea'),'Invite Code: '..(if codeVisible then lobby.Code or '??????' else '??????'))
  local state=child(code,'StateChange')
  local hidden=state and state:FindFirstChild('Hidden',true);local shown=state and state:FindFirstChild('Visible',true)
  if hidden then hidden.Visible=not codeVisible end;if shown then shown.Visible=codeVisible end
 end
 if noticeController then noticeController:Update(lobby) end
end
for key,choices in settingChoices do
 for _,choice in choices do
  connect(choice.Button.Activated,function()
   if key=='Size' and (rules.Sizes[choice.Id] or 0)<(gui:GetAttribute('PartySize') or 1) then return end
   settings[key]=choice.Id;renderCreation()
  end)
 end
end
local function openSelection(name)
 selection.Visible=true
 selection.MapFrame.Visible=name=='MapFrame';selection.ModifierFrame.Visible=name=='ModifierFrame'
end
connect(button(create.MapInfo.ChooseMap).Activated,function() openSelection('MapFrame') end)
connect(button(create.MapInfo.ModifierSelection).Activated,function() openSelection('ModifierFrame') end)
for _,choice in mapChoices do
 connect(choice.Button.Activated,function() settings.Map=choice.Id;selection.Visible=false;renderCreation() end)
end
for _,choice in modifierChoices do
 connect(choice.Button.Activated,function()
  if choice.Id=='None' then settings.Modifiers={}
  else settings.Modifiers[choice.Id]=if settings.Modifiers[choice.Id] then nil else true end
  selection.Visible=false;renderCreation()
 end)
end
connect(button(home.Options.Create).Activated,function()
 local leader=gui:GetAttribute('PartyLeaderId')
 if leader and leader~=player.UserId then errorMessage('Only your party leader can create a matchmaking lobby.');return end
 reset();page(create)
end)
local homeOptions=home:FindFirstChild('Options') or root:WaitForChild('Options')
connect(button(homeOptions.Lobbies).Activated,function() if viewer then page(viewer) end end)
local back=child(child(home,'SecondaryOptions'),'Return')
if button(back) then connect(button(back).Activated,function() root.Visible=false end) end
connect(button(create.Options.Cancel).Activated,function() reset();page(home) end)
connect(button(create.Options.Create).Activated,function()
 local leader=gui:GetAttribute('PartyLeaderId')
 if leader and leader~=player.UserId then errorMessage('Only your party leader can create a matchmaking lobby.');return end
 invoke('Create',settings)
end)
connect(button(view.Options.Leave).Activated,function() invoke('Leave') end)
connect(button(view.Options.Start).Activated,function()
 if busy or not lobby or lobby.HostId~=player.UserId or lobby.Status~='Open' then return end
 local id=lobby.Id
 if noticeController then noticeController:SetPending(id,true) end
 local result=invoke('Start')
 if noticeController then noticeController:SetPending(id,result~=nil and result.Success==true) end
end)
local state=child(child(view,'PrivateLobbyCode'),'StateChange')
if button(state) then connect(button(state).Activated,function() codeVisible=not codeVisible;renderLobby() end) end
connect(updates.OnClientEvent,apply)
connect(profileCard:GetPropertyChangedSignal('Visible'),function()
 if restoreProfile and not profileCard.Visible then restoreProfile=false;root.Visible=true;if lobby then page(view) else page(home) end end
end)
connect(root:GetPropertyChangedSignal('Visible'),function()
 if root.Visible and not restoreProfile then if lobby then page(view) else page(home) end end
end)
connect(gui:GetAttributeChangedSignal('PartySize'),function() if settings then renderCreation() end end)
script.Destroying:Connect(function()
 for _,connection in connections do connection:Disconnect() end
 clearSlots()
 if browser then browser:Destroy() end
 if noticeController then noticeController:Destroy() end
end)
reset();page(home)
if viewer then
 browser=require(Rep.GameModules:WaitForChild('MatchmakingBrowserUI')).Start({Root=root,Viewer=viewer,Player=player,
  Invoke=invoke,Home=function() page(home) end,Button=button,Text=text,Mark=mark,CollectChoices=collectChoices,Difficulty=setDifficulty})
end
noticeController=require(Rep.GameModules:WaitForChild('MatchmakingNoticeUI')).Start({Gui=gui,Root=root,Start=view.Options.Start,
 Player=player,Rules=rules,Maps=maps,Text=text,Button=button,Difficulty=setDifficulty,Open=function()
  if not lobby then return end
  local partyMenu=gui:FindFirstChild('PartyMenu');if partyMenu then partyMenu.Visible=false end
  restoreProfile=false;profileCard.Visible=false;root.Visible=true;page(view)
 end})
noticeController:Update(lobby)
task.spawn(function() invoke('Status') end)
