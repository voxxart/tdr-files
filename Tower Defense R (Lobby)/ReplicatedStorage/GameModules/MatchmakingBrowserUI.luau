-- Client-only UI controller. Directory results contain public metadata, never invite/access codes.
local Rep=game:GetService('ReplicatedStorage')
local Tween=game:GetService('TweenService')
local Model=require(script.Parent.MatchmakingBrowserModel)
local Rules=require(script.Parent.MatchmakingConfig)
local Maps=require(Rep.MapIndex)
local UI={};UI.__index=UI
local function connect(list,signal,fn) local c=signal:Connect(fn);table.insert(list,c);return c end
local function normalize(name) return string.lower(name):gsub('[%W_]','') end
function UI:Visible() return self.Alive and self.Root.Visible and self.Viewer.Visible end
function UI:Capacity()
 local area=self.Area;local grid=self.Grid
 local size=area.AbsoluteSize;local width,height=size.X,size.Y
 local padding=area:FindFirstChildWhichIsA('UIPadding')
 if padding then
  width-=padding.PaddingLeft.Scale*size.X+padding.PaddingLeft.Offset+padding.PaddingRight.Scale*size.X+padding.PaddingRight.Offset
  height-=padding.PaddingTop.Scale*size.Y+padding.PaddingTop.Offset+padding.PaddingBottom.Scale*size.Y+padding.PaddingBottom.Offset
 end
 local cell=grid.AbsoluteCellSize
 local cellWidth=if cell.X>0 then cell.X else grid.CellSize.X.Scale*size.X+grid.CellSize.X.Offset
 local cellHeight=if cell.Y>0 then cell.Y else grid.CellSize.Y.Scale*size.Y+grid.CellSize.Y.Offset
 return Model.Capacity(width,height,cellWidth,cellHeight,grid.CellPadding.X.Scale*size.X+grid.CellPadding.X.Offset,
  grid.CellPadding.Y.Scale*size.Y+grid.CellPadding.Y.Offset,grid.FillDirectionMaxCells,grid.FillDirection==Enum.FillDirection.Vertical)
end
function UI:Error(message)
 self.Area.Visible=false;self.ErrorCodes.Visible=true
 local errorFrame=self.ErrorCodes:FindFirstChild('Error');if errorFrame and errorFrame:IsA('GuiObject') then errorFrame.Visible=true end
 self.API.Text(self.ErrorCodes:FindFirstChild('Error') and self.ErrorCodes.Error:FindFirstChild('ErrorLabel'),message)
end
function UI:Hover(row,shown)
 if not row.Hover or row.Dead then return end
 if shown and row.Full then return end
 row.HoverVersion+=1;local version=row.HoverVersion
 for _,tween in row.Tweens do tween:Cancel() end;table.clear(row.Tweens)
 row.Hover.Visible=true
 for object,authored in row.Opacity do
  local goals={}
  for property,value in authored do goals[property]=if shown then value else 1 end
  local tween=Tween:Create(object,TweenInfo.new(.15,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),goals)
  table.insert(row.Tweens,tween);tween:Play()
 end
 if not shown then task.delay(.15,function() if not row.Dead and row.HoverVersion==version then row.Hover.Visible=false end end) end
end
function UI:DestroyRow(id)
 local row=self.Rows[id];if not row then return end
 row.Dead=true
 for _,connection in row.Connections do connection:Disconnect() end
 for _,tween in row.Tweens do tween:Cancel() end
 row.Frame:Destroy();self.Rows[id]=nil
end
function UI:MakeRow(entry)
 local frame=self.Template:Clone();frame.Name=entry.Name;frame.Visible=false;frame.Parent=self.Area
 local row={Frame=frame,Connections={},Tweens={},Opacity={},HoverVersion=0,Full=false,Hover=frame:FindFirstChild('JoinHover')}
 self.Rows[entry.Id]=row
 if row.Hover then
  local objects={row.Hover}
  if not row.Hover:IsA('CanvasGroup') then for _,object in row.Hover:GetDescendants() do table.insert(objects,object) end end
  for _,object in objects do
   local properties={}
   if object:IsA('CanvasGroup') then properties.GroupTransparency=object.GroupTransparency
   elseif object:IsA('GuiObject') then
    properties.BackgroundTransparency=object.BackgroundTransparency
    if object:IsA('TextLabel') or object:IsA('TextButton') then properties.TextTransparency=object.TextTransparency end
    if object:IsA('ImageLabel') or object:IsA('ImageButton') then properties.ImageTransparency=object.ImageTransparency end
   elseif object:IsA('UIStroke') then properties.Transparency=object.Transparency end
   if next(properties) then row.Opacity[object]=properties;for key in properties do object[key]=1 end end
  end
  row.Hover.Visible=false
 end
 connect(row.Connections,frame.MouseEnter,function() self:Hover(row,true) end)
 connect(row.Connections,frame.MouseLeave,function() self:Hover(row,false) end)
 local interact=self.API.Button(frame:FindFirstChild('Interact'))
 row.Interact=interact
 if interact then connect(row.Connections,interact.Activated,function()
  if row.Full or self.Joining or not self:Visible() then return end
  self.Joining=true
  local result=self.API.Invoke('JoinPublic',entry.Id)
  self.Joining=false
  if not self.Alive then return end
  if result and result.Unavailable then
   if result.Unavailable.Full then self:SetFull(row,true) else self:DestroyRow(entry.Id) end
  end
  if self:Visible() then self:Refresh() end
 end) end
 return row
end
function UI:SetFull(row,full)
 row.Full=full
 local overlay=row.Frame:FindFirstChild('Full');if overlay then overlay.Visible=full end
 if row.Interact then row.Interact.Active=not full;row.Interact.Interactable=not full end
 if full then self:Hover(row,false) end
end
function UI:Render()
 if not self.Alive then return end
 local capacity=self:Capacity()
 if capacity<=0 then return end
 local entries,page,count=Model.Page(self.Entries,self.Page,capacity);self.Page=page
 local wanted={}
 for index,entry in entries do
  wanted[entry.Id]=true
  local row=self.Rows[entry.Id] or self:MakeRow(entry)
  local data=Maps.Maps[entry.Settings.Map]
  row.Frame.Name=entry.Name;row.Frame.LayoutOrder=index
  self.API.Text(row.Frame:FindFirstChild('LobbyName'),entry.Name)
  self.API.Text(row.Frame:FindFirstChild('MapName'),string.format('%s (%gx Rewards)',entry.Settings.Map,Rules.Reward(entry.Settings,Maps)))
  self.API.Text(row.Frame:FindFirstChild('Gamemode'),string.upper(entry.Settings.Mode)..' MODE')
  self.API.Text(row.Frame:FindFirstChild('PlayerCount'),tostring(entry.Count)..'/'..tostring(entry.Settings.MaxPlayers))
  local image=row.Frame:FindFirstChild('MapImage') or row.Frame:FindFirstChild('Icon');if image and data then image.Image=data.Image end
  local difficulty=row.Frame:FindFirstChild('Difficulty');if difficulty and data then self.API.Difficulty(difficulty,data.Difficulty) end
  self:SetFull(row,entry.Count>=entry.Settings.MaxPlayers)
  row.Frame.Visible=true
 end
 local remove={};for id in self.Rows do if not wanted[id] then table.insert(remove,id) end end
 for _,id in remove do self:DestroyRow(id) end
 self.API.Text(self.Pages:FindFirstChild('Page'),string.format('%d/%d',page,count))
 local back=self.API.Button(self.Pages:FindFirstChild('BackPage'));local forward=self.API.Button(self.Pages:FindFirstChild('ForwardPage'))
 if back then back.Interactable=page>1 end;if forward then forward.Interactable=page<count end
 if #self.Entries==0 then
  local region=self.Filters.Region or self.OwnRegion or 'ANY'
  self:Error(if region=='ANY' then 'No Active Lobbies' else 'No Active Lobbies in Your Region ('..region..')')
 else self.Area.Visible=true;self.ErrorCodes.Visible=false end
end
function UI:Refresh()
 if not self:Visible() then return end
 local capacity=self:Capacity();if capacity<=0 then return end
 if self.InFlight then self.Pending=true;return end
 self.InFlight=true;self.Pending=false
 local epoch=self.Epoch
 local query=table.clone(self.Filters);query.Capacity=capacity
 task.spawn(function()
  local ok,result=pcall(self.Remote.InvokeServer,self.Remote,query)
  self.InFlight=false
  if not self.Alive then return end
  if epoch==self.Epoch and self:Visible() then
   if ok and type(result)=='table' then
    if result.Region then self.OwnRegion=result.Region end
    if result.RetryAfter then
     task.delay(math.clamp(result.RetryAfter,1,5),function() if epoch==self.Epoch then self:Refresh() end end)
    elseif result.Error then self:Error(result.Error)
    elseif type(result.Entries)=='table' then self.Entries=result.Entries;self:Render();self:Marks() end
   else self:Error('Unable to load lobbies. Please try again.') end
  end
  if self.Pending then self.Pending=false;self:Refresh() end
 end)
end
function UI:Marks()
 for key,choices in self.Choices do
  local selected=if key=='Region' then self.Filters.Region or self.OwnRegion else self.Filters[key]
  for _,choice in choices do self.API.Mark(choice.Option,selected==choice.Id) end
 end
end
function UI:Reset()
 self.Filters={Mode='Any',Size='Any',Modifiers='Any'};self.Page=1;self.Entries={};self.Epoch+=1
 self:CloseModals();self.CodeInput.Text='';self:Marks()
 local remove={};for id in self.Rows do table.insert(remove,id) end;for _,id in remove do self:DestroyRow(id) end
end
function UI:CloseModals()
 for _,modal in self.Modals do modal.Visible=false end
end
function UI:OpenModal(modal)
 self:CloseModals();modal.Visible=true
end
function UI:Destroy()
 self.Alive=false;self.Epoch+=1
 for _,connection in self.Connections do connection:Disconnect() end
 local remove={};for id in self.Rows do table.insert(remove,id) end;for _,id in remove do self:DestroyRow(id) end
end
function UI.Start(api)
 local viewer=api.Viewer
 local self=setmetatable({API=api,Root=api.Root,Viewer=viewer,Alive=true,Epoch=0,Page=1,Rows={},Entries={},Connections={},Choices={},
  Area=viewer:WaitForChild('ViewLobbies'),ErrorCodes=viewer:WaitForChild('ErrorCodes'),Pages=viewer:WaitForChild('PageButtons'),
  Remote=Rep:WaitForChild('MatchmakingBrowse'),Filters={Mode='Any',Size='Any',Modifiers='Any'}},UI)
 self.Template=self.Area:WaitForChild('Template');self.Template.Visible=false
 self.Grid=self.Area:FindFirstChildWhichIsA('UIGridLayout');assert(self.Grid,'LobbyViewer.ViewLobbies requires UIGridLayout')
 self.Grid.SortOrder=Enum.SortOrder.LayoutOrder
 self.CodeJoiner=viewer:WaitForChild('CodeJoiner');self.CodeInput=self.CodeJoiner:WaitForChild('CodeInput')
 local filters=viewer:WaitForChild('Filters');local regions=viewer:WaitForChild('Regions')
 self.Modals={self.CodeJoiner,filters,regions};self:CloseModals()
 local function wire(object,fn)
  local control=api.Button(object)
  if control then connect(self.Connections,control.Activated,fn) end
 end
 wire(viewer.Options.Back,function() self.Epoch+=1;self:CloseModals();api.Home() end)
 wire(viewer.Options.CodeJoin,function() self:OpenModal(self.CodeJoiner) end)
 wire(viewer.Options.Filters,function() self:OpenModal(filters) end)
 wire(viewer.Options.RegionSelection,function() self:OpenModal(regions) end)
 wire(self.CodeJoiner.Back,function() self.CodeJoiner.Visible=false end)
 wire(self.CodeJoiner.Join,function() if self.Joining then return end;self.Joining=true;api.Invoke('JoinCode',self.CodeInput.Text);self.Joining=false end)
 wire(filters:FindFirstChild('Close'),function() filters.Visible=false end)
 wire(regions:FindFirstChild('Close'),function() regions.Visible=false end)
 wire(self.Pages.BackPage,function() self.Page-=1;self:Render() end)
 wire(self.Pages.ForwardPage,function() self.Page+=1;self:Render() end)
 local general=filters.SettingsArea.GeneralSettings
 local ids={Mode={any='Any',casual='Casual',easy='Easy',normal='Normal',hard='Hard'},
  Size={any='Any',duo='Duo',trio='Trio',squad='Squad',sqaud='Squad',squads='Squad'},
  Modifiers={any='Any',on='On',off='Off'},Region={}}
 for id in Model.Regions do ids.Region[normalize(id)]=id end
 for key,container in {Mode=general.Gamemode.ButtonSection,Size=general.LobbySize.ButtonSection,
  Modifiers=general.Modifiers.ButtonSection,Region=regions.SettingsArea.GeneralSettings} do
  self.Choices[key]=api.CollectChoices(container,ids[key])
  for _,choice in self.Choices[key] do
   connect(self.Connections,choice.Button.Activated,function()
    self.Filters[key]=choice.Id;self.Page=1;self.Epoch+=1;self.Entries={};self:Marks();self:Render();self:Refresh()
   end)
  end
 end
 local function visibility()
  self.Epoch+=1
  if self:Visible() then self.OwnRegion=api.Player:GetAttribute('MatchmakingRegion') or self.OwnRegion;self:Marks();self:Refresh()
  else
   self:CloseModals();self.Entries={};self.Page=1
   local remove={};for id in self.Rows do table.insert(remove,id) end;for _,id in remove do self:DestroyRow(id) end
  end
 end
 connect(self.Connections,viewer:GetPropertyChangedSignal('Visible'),visibility)
 connect(self.Connections,self.Root:GetPropertyChangedSignal('Visible'),visibility)
 local resizeVersion=0
 local function resized()
  self:Render();resizeVersion+=1;local version=resizeVersion
  if self:Visible() then
   self.Epoch+=1
   task.delay(.15,function() if self.Alive and version==resizeVersion then self:Refresh() end end)
  end
 end
 connect(self.Connections,self.Area:GetPropertyChangedSignal('AbsoluteSize'),resized)
 connect(self.Connections,self.Grid:GetPropertyChangedSignal('AbsoluteCellSize'),resized)
 connect(self.Connections,api.Player:GetAttributeChangedSignal('MatchmakingRegion'),function()
  self.OwnRegion=api.Player:GetAttribute('MatchmakingRegion');self:Marks()
  if not self.Filters.Region then self.Epoch+=1;self:Refresh() end
 end)
 task.spawn(function()
  while self.Alive do task.wait(Model.RefreshSeconds);if self.Alive then self:Refresh() end end
 end)
 visibility()
 return self
end
return UI
