-- Keyed cards and event-driven updates; thumbnail URLs are cached by Roblox itself.
local Http=game:GetService('HttpService')
local UI={}
UI.__index=UI
local function child(object,name) return object and object:FindFirstChild(name) end
local function button(object)
 if not object then return end
 if object:IsA('GuiButton') then return object end
 return child(object,'Button') or object:FindFirstChildWhichIsA('GuiButton',true)
end
local function text(object,value)
 if object and (object:IsA('TextLabel') or object:IsA('TextButton') or object:IsA('TextBox')) then object.Text=value end
end
local function avatar(object,id)
 if object then object.Image='rbxthumb://type=AvatarHeadShot&id='..tostring(id)..'&w=150&h=150' end
end
local function selected(tab,active)
 local control=button(tab)
 local stroke=control and (child(control,'Stroke') or control:FindFirstChildWhichIsA('UIStroke',true))
 if stroke and stroke:IsA('UIStroke') then stroke.Color=if active then Color3.fromRGB(255,255,255) else Color3.fromRGB(80,80,80) end
end
function UI:Connect(signal,callback,list)
 local connection=signal:Connect(callback);table.insert(list or self.Connections,connection);return connection
end
function UI:Activate(control,callback,list,requiresIdle)
 if not control then return end
 self:Connect(control.Activated,function()
  if self.Dead or control.Active==false or control.Interactable==false or (requiresIdle and self.Busy) then return end
  local sound=child(child(self.Gui,'Sounds'),'Click')
  if sound and sound:IsA('Sound') then sound.TimePosition=0;sound:Play() end
  callback()
 end,list)
end
function UI:Error(message)
 if self.Notifications:Show('Error',message) then return end
 local gui=self.Gui
 local area=child(gui,'Messages') or child(child(gui,'Info'),'Errors')
 local template=child(area,'Error') or child(area,'Message') or child(area,'Template')
 if area then
  local copy
  if template and template:IsA('GuiObject') then copy=template:Clone()
  else
   copy=Instance.new('TextLabel');copy.Size=UDim2.new(1,0,0,36);copy.BackgroundTransparency=1
   copy.TextColor3=Color3.fromRGB(255,80,80);copy.TextScaled=true;copy.TextWrapped=true
  end
  copy.Name='PartyError';text(copy,message)
  for _,descendant in copy:GetDescendants() do if descendant:IsA('TextLabel') then text(descendant,message) end end
  copy.Visible=true;copy.Parent=area;area.Visible=true;self.Errors[copy]=true
  task.delay(4,function() self.Errors[copy]=nil;copy:Destroy() end)
 else warn(message) end
 local sound=child(child(gui,'Sounds'),'Error');if sound then sound:Play() end
end
function UI:Invite(id)
 if not self.State then return end
 local party=self.State.Party
 for _,member in party.Members do
  if member.UserId==id then self:Error('Error: '..member.Name..' is Already in Party');return end
 end
 local outgoing=self.State.Outgoing or {}
 if outgoing[id] or outgoing[tostring(id)] then self:Error('Error: Already an Outgoing Invite');return end
 if #party.Members>=4 then self:Error('Your party is full.');return end
 self:Invoke('Invite',id)
end
function UI:Invoke(action,arg,quiet)
 if self.Dead or self.Busy then return end
 self.Busy=true
 local ok,result=pcall(self.Request.InvokeServer,self.Request,action,arg)
 self.Busy=false
 if self.Dead then return end
 if not ok then if not quiet then self:Error('Party service is unavailable. Please try again.') end;return end
 if quiet and result and result.Error and not result.Party then return result end
 self:Apply(result)
 return result
end
function UI:QueueWatch(attempt)
 attempt=attempt or 1
 self.WatchGeneration+=1
 local generation=self.WatchGeneration
 local wanted=self.Menu.Visible and self.Page=='Party' and self.Gui.Enabled~=false
 task.delay(.2,function()
  if self.Dead or generation~=self.WatchGeneration then return end
  if self.Busy then self:QueueWatch(attempt);return end
  if self.Watching==wanted then return end
  local result=self:Invoke('Watch',{Enabled=wanted,Token=self.WatchToken},true)
  if result and not result.Error then self.Watching=wanted
  elseif attempt<3 then self:QueueWatch(attempt+1)
  else self:Error('Unable to refresh the player list. Please reopen the party menu.') end
 end)
end
function UI:SetPage(page)
 self.Page=page
 local party=page=='Party'
 self.Members.Visible=party
 self.Players.Visible=party
 if self.Friends and self.Friends~=self.Players then self.Friends.Visible=party end
 self.InviteMenu.Visible=not party
 selected(child(self.Menu,'Party'),party);selected(child(self.Menu,'Invites'),not party)
 if party and self.State then self:RenderList(self.Lists.Players,self.Roster) end
 self:QueueWatch()
end
function UI:Open()
 self.Menu.Visible=true;self:SetPage('Party')
end
function UI:Row(list,id,name)
 local row=list.Rows[id]
 if row then return row end
 local frame=list.Template:Clone();frame.Name=name;frame:SetAttribute('PartyUserId',id);frame.Parent=list.Parent;frame.Visible=true
 row={Frame=frame,Connections={}};list.Rows[id]=row
 if list.Kind=='Bar' then
  self:Activate(button(frame),function() self:Open() end,row.Connections)
 elseif list.Kind=='Members' then
  local kick=button(child(frame,'Kick'))
  self:Activate(kick,function() self:Invoke('Kick',id) end,row.Connections,true)
 elseif list.Kind=='Players' then
  local invite=button(frame)
  self:Activate(invite,function() self:Invite(id) end,row.Connections,true)
 else
  for action,nameOfButton in {Accept='Accept',Decline='Decline'} do
   local control=button(child(frame,nameOfButton))
   self:Activate(control,function() self:Invoke(action,id) end,row.Connections,true)
  end
 end
 return row
end
function UI:ClearRow(list,id)
 local row=list.Rows[id]
 for _,connection in row.Connections do connection:Disconnect() end
 row.Frame:Destroy();list.Rows[id]=nil
end
function UI:RenderList(list,values)
 local seen={}
 local party=self.State.Party
 local leader=party.LeaderId==self.Player.UserId
 for index,member in values do
  local id=member.UserId;seen[id]=true
  local row=self:Row(list,id,member.Name);local frame=row.Frame
  frame.LayoutOrder=index
  if list.Kind=='Bar' then avatar(child(button(frame),'Icon'),id)
  elseif list.Kind=='Players' then
   text(child(frame,'UserName'),member.Name);text(child(frame,'Level'),'LVL. '..tostring(member.Level))
   avatar(child(frame,'Avatar'),id)
   local control=button(frame)
   if control then
    control.Active=leader
    control.Interactable=control.Active
    control.AutoButtonColor=control.Active
   end
  else
   text(child(frame,'PlayerName'),member.Name);text(child(frame,'Level'),'LVL. '..tostring(member.Level))
   avatar(child(child(frame,'Portrait'),'Avatar'),id)
   local label=child(frame,'PlayerName')
   if label then label.TextColor3=if (list.Kind=='Invites' or id==party.LeaderId) then Color3.fromRGB(255,255,0) else Color3.fromRGB(255,255,255) end
   local kick=child(frame,'Kick');if kick then kick.Visible=list.Kind=='Members' and leader and id~=self.Player.UserId end
   if list.Kind=='Invites' then
    for _,name in {'Accept','Decline'} do local control=child(frame,name);if control then control.Visible=true end end
   end
  end
 end
 local obsolete={};for id in list.Rows do if not seen[id] then table.insert(obsolete,id) end end
 for _,id in obsolete do self:ClearRow(list,id) end
end
function UI:Apply(payload)
 if not payload or self.Dead then return end
 if payload.Notification then
  local notice=payload.Notification
  if not self.Notifications:Show(notice.Kind,notice.Text,notice.Id) and notice.Kind=='Error' then self:Error(notice.Text) end
 end
 if payload.Error then self:Error(payload.Error) end
 if not payload.Party or (payload.Version or 0)<self.Version then return end
 self.Version=payload.Version or 0
 if payload.Players then self.Roster=payload.Players;self.RosterLoaded=true end
 self.State=payload
 local party=payload.Party
 self.Gui:SetAttribute('PartySize',#party.Members)
 self.Gui:SetAttribute('PartyLeaderId',party.LeaderId)
 self.Bar.Invite.Visible=self.Version>=0 and party.LeaderId==self.Player.UserId and #party.Members<4
 self.Members.LeaveParty.Visible=party.LeaderId~=self.Player.UserId
 self:RenderList(self.Lists.Bar,party.Members)
 self:RenderList(self.Lists.Members,party.Members)
 self:RenderList(self.Lists.Invites,payload.Invites or {})
 if self.Menu.Visible and self.Page=='Party' then self:RenderList(self.Lists.Players,self.Roster) end
 local none=child(self.Players,'None');if none then none.Visible=self.RosterLoaded==true and #self.Roster==0 end
 none=child(self.InviteMenu,'None');if none then none.Visible=#(payload.Invites or {})==0 end
 local inviteTab=button(child(self.Menu,'Invites'))
 text(child(inviteTab,'TextLabel'),'Invites ('..tostring(#(payload.Invites or {}))..')')
end
function UI:Destroy()
 if self.Dead then return end
 self.Dead=true;self.WatchGeneration+=1
 self.Notifications:Destroy()
 for _,connection in self.Connections do connection:Disconnect() end
 for _,list in self.Lists do
  local ids={};for id in list.Rows do table.insert(ids,id) end
  for _,id in ids do self:ClearRow(list,id) end
 end
 for _,layout in self.Layouts do layout:Destroy() end
 for object in self.Errors do object:Destroy() end
 if self.Watching then
  local request,token=self.Request,self.WatchToken
  task.spawn(function() pcall(request.InvokeServer,request,'Watch',{Enabled=false,Token=token}) end)
 end
end
function UI.Start(options)
 local gui=options.Gui
 local self=setmetatable({Gui=gui,Player=options.Player,Request=options.Request,Bar=gui:WaitForChild('Party'),Menu=gui:WaitForChild('PartyMenu'),
  Connections={},Layouts={},Lists={},Errors={},Roster={},Version=-1,Watching=false,WatchGeneration=0,WatchToken=Http:GenerateGUID(false)},UI)
 self.Notifications=require(script.Parent:WaitForChild('PartyNotifications')).new(gui)
 self.Members=self.Menu:WaitForChild('Members')
 self.Players=self.Menu:WaitForChild('Players')
 self.Friends=self.Menu:FindFirstChild('Friends')
 self.InviteMenu=self.Menu:WaitForChild('InviteMenu')
 local function list(kind,parent,horizontal)
  local template=parent:WaitForChild('Template');template.Visible=false
  if not parent:FindFirstChildWhichIsA('UIListLayout') and not parent:FindFirstChildWhichIsA('UIGridLayout') then
   local layout=Instance.new('UIListLayout');layout.SortOrder=Enum.SortOrder.LayoutOrder
   layout.FillDirection=if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
   layout.Padding=UDim.new(0,6);layout.Parent=parent;table.insert(self.Layouts,layout)
  end
  self.Lists[kind]={Kind=kind,Parent=parent,Template=template,Rows={}}
 end
 list('Bar',self.Bar,true);list('Members',self.Members:WaitForChild('Members'))
 list('Players',self.Players:WaitForChild('Display'));list('Invites',self.InviteMenu:WaitForChild('InviteArea'))
 self.Bar.Invite.LayoutOrder=5
 self:Activate(button(self.Bar.Invite),function() self:Open() end)
 self:Activate(button(self.Members:WaitForChild('LeaveParty')),function() self:Invoke('Leave') end,nil,true)
 self:Activate(button(self.Menu:WaitForChild('Party')),function() self:SetPage('Party') end)
 self:Activate(button(self.Menu:WaitForChild('Invites')),function() self:SetPage('Invites') end)
 local close=button(self.Menu:FindFirstChild('Close'))
 self:Activate(close,function() self.Menu.Visible=false end)
 self:Connect(self.Menu:GetPropertyChangedSignal('Visible'),function() self:QueueWatch() end)
 self:Connect(gui:GetPropertyChangedSignal('Enabled'),function() self:QueueWatch() end)
 self:Connect(options.Updates.OnClientEvent,function(payload) self:Apply(payload) end)
 self.Menu.Visible=false;self.Bar.Visible=true;self:SetPage('Party')
 local stats=options.Player:FindFirstChild('leaderstats');local level=stats and stats:FindFirstChild('Level')
 self:Apply({Version=-1,Party={Id='Loading',LeaderId=options.Player.UserId,Members={{UserId=options.Player.UserId,Name=options.Player.Name,Level=level and level.Value or 0}}},Invites={},Outgoing={}})
 local function initialize(attempt)
  if self.Dead or self.Version>=0 then return end
  local result=self:Invoke('Status',nil,true)
  if result and result.Party then return end
  if attempt<4 then task.delay(.35*2^(attempt-1),function() initialize(attempt+1) end)
  else self:Error('Unable to load your party. Please reopen the party menu.') end
 end
 task.spawn(function() initialize(1) end)
 return self
end
return UI
