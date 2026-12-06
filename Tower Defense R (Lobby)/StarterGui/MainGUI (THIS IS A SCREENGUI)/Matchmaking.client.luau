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
local profileCard=gui:WaitForChild('PlayerProfileCard')
local profileOpen=gui:FindFirstChild('OpenMatchmakingProfile') or Instance.new('BindableEvent')
profileOpen.Name='OpenMatchmakingProfile';profileOpen.Parent=gui
local lobby,busy,settings,lastClosedId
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
local function setDifficulty(label,difficulty,display)
 text(label,display or difficulty)
 if label then for _,gradient in label:GetDescendants() do
  if gradient:IsA('UIGradient') then gradient.Enabled=gradient.Name==difficulty or gradient.Name==difficulty:gsub(' ','') end
 end end
end
local function mapInfo(area,current,isLobby)
 local data=maps.Maps[current.Map]
 if not data then return end
 local image=child(area,'MapImage');if image then image.Image=data.Image end
 text(child(area,'MapName'),current.Map)
 -- Creation has one difficulty label; it reflects the selected gamemode.
 -- LobbyView has separate map-difficulty and gamemode labels.
 setDifficulty(child(area,'Difficulty'),data.Difficulty,if isLobby then data.Difficulty else current.Mode)
 text(child(area,'Gamemode'),current.Mode)
 text(child(area,'RewardMultiplier'),string.format('%gx Rewards',rules.Reward(current,maps)))
 local modifiers=child(area,'Modifiers')
 if modifiers then for _,option in modifiers:GetChildren() do
  if option:IsA('GuiObject') then option.Visible=current.Modifiers[option.Name]==true end
 end end
end
local function renderCreation()
 for category,key in {Visibility='Visibility',MaxPlayers='Size',Gamemode='Mode'} do
  local options=create.Settings[category].Options
  for _,option in options:GetChildren() do if option:IsA('GuiObject') and button(option) then mark(option,settings[key]==option.Name) end end
 end
 mapInfo(create.MapInfo,settings,false)
 for _,option in selection.ModifierFrame:GetChildren() do
  if option:IsA('GuiObject') then mark(option,settings.Modifiers[option.Name]==true) end
 end
end
local function reset()
 settings={Visibility='Public',Size='Squad',Mode='Normal',Map=maps.MapNames[1],Modifiers={}}
 renderCreation()
end
local renderLobby
local function apply(result)
 if not result then return end
 if result.Error then errorMessage(result.Error) end
 if result.Closed then
  lastClosedId=result.Id or (lobby and lobby.Id)
  if not lobby or not result.Id or lobby.Id==result.Id then lobby=nil;codeVisible=false;page(home) end
 end
 if result.Lobby then
  if result.Lobby.Id==lastClosedId or (lobby and lobby.Id==result.Lobby.Id and lobby.Version>result.Lobby.Version) then return end
  if not lobby or lobby.Id~=result.Lobby.Id then codeVisible=false end
  lobby=result.Lobby;renderLobby();page(view)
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
 for _,object in slot:GetDescendants() do if object:IsA('GuiObject') then defaults[object]=object.Visible end end
 local icon=slot:WaitForChild('PlayerIcon')
 local kick=icon:FindFirstChild('Close')
 local load=button(slot:FindFirstChild('Loadout') or slot:FindFirstChild('LoadoutButton'))
 if kick then
  kick.Visible=false
  connect(icon.MouseEnter,function() kick.Visible=lobby~=nil and lobby.HostId==player.UserId and slot:GetAttribute('MemberUserId')~=nil and slot:GetAttribute('MemberUserId')~=player.UserId and lobby.Status=='Open' end)
  connect(icon.MouseLeave,function() kick.Visible=false end)
  connect(kick.Activated,function() local id=slot:GetAttribute('MemberUserId');if id then invoke('Kick',id) end end)
 end
 if load then connect(load.Activated,function()
  local id=slot:GetAttribute('MemberUserId');if not id or not lobby then return end
  for _,member in lobby.Members do if member.UserId==id then
   restoreProfile=true;root.Visible=false;profileOpen:Fire(member);break
  end end
 end) end
 return {Frame=slot,Defaults=defaults,Icon=icon,Kick=kick}
end
renderLobby=function()
 if not lobby then return end
 mapInfo(view.MapInfo,lobby.Settings,true)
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
end
for category,key in {Visibility='Visibility',MaxPlayers='Size',Gamemode='Mode'} do
 for _,option in create.Settings[category].Options:GetChildren() do
  local control=button(option)
  if option:IsA('GuiObject') and control then connect(control.Activated,function() settings[key]=option.Name;renderCreation() end) end
 end
end
local function openSelection(name)
 selection.Visible=true
 selection.MapFrame.Visible=name=='MapFrame';selection.ModifierFrame.Visible=name=='ModifierFrame'
end
connect(button(create.MapInfo.ChooseMap).Activated,function() openSelection('MapFrame') end)
connect(button(create.MapInfo.ModifierSelection).Activated,function() openSelection('ModifierFrame') end)
for _,option in selection.MapFrame:GetChildren() do
 local vote=option:FindFirstChild('Vote')
 if vote and maps.Maps[option.Name] then connect(button(vote).Activated,function() settings.Map=option.Name;selection.Visible=false;renderCreation() end) end
end
for _,option in selection.ModifierFrame:GetChildren() do
 local vote=option:FindFirstChild('Vote')
 if vote then
  local control=button(vote)
  if rules.Modifiers[option.Name] then connect(control.Activated,function()
   settings.Modifiers[option.Name]=if settings.Modifiers[option.Name] then nil else true
   selection.Visible=false;renderCreation()
  end) else control.Active=false end
 end
end
connect(button(home.Options.Create).Activated,function() reset();page(create) end)
connect(button(home.Options.Lobbies).Activated,function() if viewer then page(viewer) end end)
local back=child(child(home,'SecondaryOptions'),'Return')
if button(back) then connect(button(back).Activated,function() root.Visible=false end) end
connect(button(create.Options.Cancel).Activated,function() reset();page(home) end)
connect(button(create.Options.Create).Activated,function() invoke('Create',settings) end)
connect(button(view.Options.Leave).Activated,function() invoke('Leave') end)
connect(button(view.Options.Start).Activated,function() invoke('Start') end)
local state=child(child(view,'PrivateLobbyCode'),'StateChange')
if button(state) then connect(button(state).Activated,function() codeVisible=not codeVisible;renderLobby() end) end
connect(updates.OnClientEvent,apply)
connect(profileCard:GetPropertyChangedSignal('Visible'),function()
 if restoreProfile and not profileCard.Visible then restoreProfile=false;root.Visible=true;if lobby then page(view) else page(home) end end
end)
connect(root:GetPropertyChangedSignal('Visible'),function()
 if root.Visible and not restoreProfile then if lobby then page(view) else page(home) end end
end)
script.Destroying:Connect(function()
 for _,connection in connections do connection:Disconnect() end
 for _,entry in slots do entry.Frame:Destroy() end
end)
reset();page(home)
task.spawn(function() invoke('Status') end)
