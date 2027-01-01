local Run=game:GetService('RunService')
local Input=game:GetService('UserInputService')
local Tween=game:GetService('TweenService')
local Abilities=require(script.Parent.TowerAbilities)
local Roster=require(script.Parent.AbilityRoster)
local Hotbar={};Hotbar.__index=Hotbar
-- Retain only type names across HUD resets during this client session.
local rememberedOrder={}
local watchedValues={Owner=true,CTA=true,CavlryAbility=true,Gunslinger=true,SergeantRage=true,Follow=true,Pursuit=true,
 CanBuff=true,ABILITYACTIVE=true,Stunned=true,HealthValue=true,AbilityCost=true,Corruption=true,Corrupted=true}
local function disconnect(list) for _,c in list do c:Disconnect() end;table.clear(list) end
local function set(object,key,value) if object and object[key]~=value then object[key]=value end end
local function overlay(button,name,visible)
 local frame=button and button:FindFirstChild(name)
 if frame then set(frame,'Visible',visible) end
 return frame
end
local function cooldown(button,remaining,show)
 local frame=overlay(button,'Cooldown',show)
 local count=frame and frame:FindFirstChild('Count')
 if count then set(count,'Text',tostring(math.ceil(remaining))) end
 local value=button and button:FindFirstChild('ACooldown')
 if value and value:IsA('ValueBase') then set(value,'Value',remaining) end
end
local function bind(list,signal,fn) local c=signal:Connect(fn);table.insert(list,c);return c end
function Hotbar.new(panel,upgrade,options)
 local self=setmetatable({Panel=panel,Upgrade=upgrade,Options=options,Roster=Roster.new(options.Player.Name),
  Connections={},Bindings={},Buttons={},KeysDown={},Dirty=true,Elapsed=0,SelectionSerial=0},Hotbar)
 if panel then
  self.Position=panel.Position
  self.Scale=panel:FindFirstChildWhichIsA('UIScale')
  if not self.Scale then self.Scale=Instance.new('UIScale');self.Scale.Name='AbilityHotbarMotion';self.Scale.Parent=panel;self.CreatedScale=true end
  self.BaseScale=self.Scale.Scale
  panel.Visible=false
 end
 local helicopter=panel and panel:FindFirstChild('HelicopterAbilities')
 self.Helicopter=helicopter
 for _,name in Abilities.Names do
  local parent=if name=='Follow' or name=='Pursuit' then helicopter else panel
  local button=parent and parent:FindFirstChild(name)
  if button and button:IsA('GuiButton') then
   self.Buttons[name]=button;button.Visible=false
   bind(self.Connections,button.Activated,function() self:Activate(name,false) end)
   bind(self.Connections,button.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then self:Preview(name) end
   end)
   bind(self.Connections,button.InputEnded,function() self:ClearPreview() end)
   bind(self.Connections,button.MouseLeave,function() self:ClearPreview() end)
  end
  local upgradeButton=upgrade.TowerStats.Abilities:FindFirstChild(name)
  if upgradeButton then bind(self.Connections,upgradeButton.Activated,function() self:Activate(name,true) end) end
 end
 local function track(model) self:Track(model) end
 bind(self.Connections,options.Towers.ChildAdded,track)
 bind(self.Connections,options.Towers.ChildRemoved,function(model) self:Untrack(model) end)
 for _,model in options.Towers:GetChildren() do track(model) end
 local previous=rememberedOrder[options.Player.Name]
 if previous then
  local current=table.clone(self.Roster.Order);table.clear(self.Roster.Order)
  for _,name in previous do if self.Roster.Groups[name] then table.insert(self.Roster.Order,name) end end
  for _,name in current do if not table.find(self.Roster.Order,name) then table.insert(self.Roster.Order,name) end end
 end
 bind(self.Connections,Input.InputBegan,function(input,processed)
  if processed or Input:GetFocusedTextBox() or self:Blocked() then return end
  for _,name in self.Roster.Order do
   local key=self.Roster:Key(name)
   if input.KeyCode==Enum.KeyCode[key] then
    if not self.KeysDown[input.KeyCode] then
     self.KeysDown[input.KeyCode]={Name=name,Serial=self.SelectionSerial,Upgrade=self.Selected~=nil}
     self:SyncHeldAppearance()
     if not self.Selected then self:Preview(name) end
    end
    return
   end
  end
 end)
 bind(self.Connections,Input.InputEnded,function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then self:ClearPreview() end
  local press=self.KeysDown[input.KeyCode];self.KeysDown[input.KeyCode]=nil
  self:SyncHeldAppearance()
  if not press then return end
  self:ClearPreview()
  if press.Serial==self.SelectionSerial and not Input:GetFocusedTextBox() then self:Activate(press.Name,press.Upgrade) end
 end)
 bind(self.Connections,Input.WindowFocusReleased,function() self:ClearKeyHolds();self:ClearPreview() end)
 bind(self.Connections,Input.TextBoxFocused,function() self:ClearKeyHolds();self:ClearPreview() end)
 bind(self.Connections,Run.Heartbeat,function(dt)
  self.Elapsed+=dt
  if self.Elapsed<0.1 then return end
  self.Elapsed=0
  local blocked=self:Blocked()
  if blocked~=self.LastBlocked then self.Dirty=true;self.LastBlocked=blocked end
  if self.Dirty or next(self.Roster.Pending) then self.Dirty=false;self:Paint() end
  if self.PreviewName then self:Preview(self.PreviewName) end
 end)
 self:Paint()
 return self
end
-- The button's existing interaction script combines this local key state with
-- its real mouse hover. Only transitions are published; there is no hover loop.
function Hotbar:SyncHeldAppearance()
 for name,button in self.Buttons do
  local held=false
  for _,press in self.KeysDown do
   if press.Name==name and not press.Upgrade and press.Serial==self.SelectionSerial and self.Roster.Groups[name] then held=true;break end
  end
  if button:GetAttribute('AbilityHotbarHeld')~=held then button:SetAttribute('AbilityHotbarHeld',held) end
 end
end
function Hotbar:ClearKeyHolds()
 table.clear(self.KeysDown);self:SyncHeldAppearance()
end
function Hotbar:Blocked()
 return self.Destroyed or self.Options.Blocked()
end
function Hotbar:Track(model)
 if self.Bindings[model] then return end
 local record={Connections={},ConfigConnections={},Values={}}
 self.Bindings[model]=record
 local function changed()
  if self.Destroyed or not self.Bindings[model] then return end
  self.Roster:Update(model);self.Dirty=true
 end
 local function configChanged()
  disconnect(record.ConfigConnections)
  for _,c in record.Values do c:Disconnect() end;table.clear(record.Values)
  local config=model:FindFirstChild('Config')
  local owner=config and config:FindFirstChild('Owner')
  local own=owner and owner.Value==self.Options.Player.Name
  local function watch(value)
   if (own or value.Name=='Owner') and watchedValues[value.Name] and value:IsA('ValueBase') and not record.Values[value] then
    record.Values[value]=value.Changed:Connect(if value.Name=='Owner' then configChanged else changed)
   end
  end
  if config then
   for _,value in config:GetDescendants() do watch(value) end
   bind(record.ConfigConnections,config.DescendantAdded,function(value)
    if value.Name=='Owner' then configChanged()
    elseif own and (watchedValues[value.Name] or value.Name=='PossibleModes' or value.Name=='DISABLED') then watch(value);changed() end
   end)
   bind(record.ConfigConnections,config.DescendantRemoving,function(value)
    local c=record.Values[value];if c then c:Disconnect();record.Values[value]=nil end
    -- DescendantRemoving fires before ancestry changes; coalesce after removal.
    if value.Name=='Owner' then task.defer(configChanged)
    elseif own and (watchedValues[value.Name] or value.Name=='PossibleModes' or value.Name=='DISABLED') then task.defer(changed) end
   end)
   if own then bind(record.ConfigConnections,config:GetAttributeChangedSignal('StunnedUntil'),changed) end
  end
  changed()
 end
 bind(record.Connections,model.ChildAdded,function(child) if child.Name=='Config' then configChanged() end end)
 bind(record.Connections,model.ChildRemoved,function(child) if child.Name=='Config' then configChanged() end end)
 bind(record.Connections,model:GetAttributeChangedSignal('AbilityCooldownRemaining'),function() self.Dirty=true end)
 configChanged()
end
function Hotbar:Untrack(model)
 local record=self.Bindings[model]
 if not record then return end
 self.Bindings[model]=nil
 disconnect(record.Connections);disconnect(record.ConfigConnections)
 for _,c in record.Values do c:Disconnect() end;table.clear(record.Values)
 self.Roster:Remove(model);self.Dirty=true
 if self.PreviewTower==model then self:ClearPreview() end
end
function Hotbar:SetSelection(model)
 if self.Selected~=model then
  self.Selected=model;self.SelectionSerial+=1;self:ClearKeyHolds();self:ClearPreview()
 end
 self.Dirty=true
 self:Paint()
end
function Hotbar:Show(show)
 if not self.Panel or self.Showing==show then return end
 self.Showing=show;self.MotionSerial=(self.MotionSerial or 0)+1
 local serial=self.MotionSerial
 if self.Motion then self.Motion:Cancel() end
 if self.ScaleMotion then self.ScaleMotion:Cancel() end
 if show then self.Panel.Visible=true end
 local position=if show then self.Position else self.Position+UDim2.fromOffset(20,0)
 self.Motion=Tween:Create(self.Panel,TweenInfo.new(0.18,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Position=position})
 self.ScaleMotion=Tween:Create(self.Scale,TweenInfo.new(0.18,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Scale=self.BaseScale*(if show then 1 else 0.94)})
 self.Motion.Completed:Once(function()
  if not self.Destroyed and self.MotionSerial==serial and not show then self.Panel.Visible=false end
 end)
 self.Motion:Play();self.ScaleMotion:Play()
end
function Hotbar:Paint()
 if self.Destroyed then return end
 local blocked=self:Blocked()
 local hasUpgradeAbility=false
 for _,name in Abilities.Names do
  local count,ready,remaining=self.Roster:State(name)
  local button=self.Buttons[name]
  if button then
   set(button,'Visible',count>0)
   set(button,'LayoutOrder',table.find(self.Roster.Order,name) or 100)
   set(button,'Active',not blocked and not self.Selected and ready>0)
   set(button,'Interactable',not blocked and not self.Selected and ready>0)
   set(button:FindFirstChild('Amount'),'Text',tostring(ready))
   set(button:FindFirstChild('Keybind'),'Text',self.Roster:Key(name))
   overlay(button,'Locked',false)
   overlay(button,'Disabled',count>0 and ready==0 and remaining<=0)
   cooldown(button,remaining,ready==0 and remaining>0)
  end
  local selected=self.Selected
  local config=selected and selected:FindFirstChild('Config')
  local upgradeButton=self.Upgrade.TowerStats.Abilities:FindFirstChild(name)
  if upgradeButton then
   local has=Abilities.Has(config,name)
   hasUpgradeAbility=hasUpgradeAbility or has
   local owner=config and config:FindFirstChild('Owner')
   local own=owner and owner.Value==self.Options.Player.Name
   set(upgradeButton,'Visible',has)
   set(upgradeButton:FindFirstChild('Keybind'),'Text',if has then self.Roster:Key(name) else '')
   local allowed=has and own and not blocked and not self.Roster:PendingNow(selected) and Abilities.Ready(selected,name)
   set(upgradeButton,'Active',allowed==true);set(upgradeButton,'Interactable',allowed==true)
   overlay(upgradeButton,'Locked',has and not own)
   overlay(upgradeButton,'Disabled',has and Abilities.Blocked(config))
   local cd=if selected then self.Roster:Cooldown(selected) else 0
   cooldown(upgradeButton,cd,has and cd>0)
  end
 end
 if hasUpgradeAbility then set(self.Upgrade.TowerStats.Abilities,'Visible',true) end
 if self.Helicopter then
  local has=self.Roster.Groups.Follow~=nil or self.Roster.Groups.Pursuit~=nil
  set(self.Helicopter,'Visible',has)
  set(self.Helicopter,'LayoutOrder',math.min(table.find(self.Roster.Order,'Follow') or 100,table.find(self.Roster.Order,'Pursuit') or 100))
 end
 self:Show(#self.Roster.Order>0 and not self.Selected and not blocked)
 for key,press in self.KeysDown do if not self.Roster.Groups[press.Name] then self.KeysDown[key]=nil end end
 if blocked then self:ClearKeyHolds() else self:SyncHeldAppearance() end
 if blocked or self.Selected then self:ClearPreview() end
end
function Hotbar:Nearest(name)
 local character=self.Options.Player.Character
 local root=character and (character.PrimaryPart or character:FindFirstChild('HumanoidRootPart'))
 return self.Roster:Nearest(name,root and root.Position)
end
function Hotbar:Preview(name)
 if self:Blocked() or self.Selected or not self.Showing then self:ClearPreview();return end
 local model=self:Nearest(name)
 if not model then self:ClearPreview();return end
 self.PreviewName=name;self.PreviewTower=model
 if not self.Highlight then
  local h=Instance.new('Highlight');h.Name='AbilityTowerPreview';h.FillColor=Color3.fromRGB(80,205,255)
  h.OutlineColor=Color3.fromRGB(200,245,255);h.FillTransparency=0.8;h.OutlineTransparency=0.15
  h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;h.Parent=self.Options.Visual or workspace
  self.Highlight=h
 end
 if self.Highlight.Adornee~=model then
  if self.PreviewTween then self.PreviewTween:Cancel() end
  self.Highlight.FillTransparency=1
  self.PreviewTween=Tween:Create(self.Highlight,TweenInfo.new(0.14,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{FillTransparency=0.8})
  self.PreviewTween:Play()
 end
 self.Highlight.Adornee=model;self.Highlight.Enabled=true
end
function Hotbar:ClearPreview()
 self.PreviewName=nil;self.PreviewTower=nil
 if self.Highlight then self.Highlight.Adornee=nil;self.Highlight.Enabled=false end
end
function Hotbar:Activate(name,upgrade)
 if self:Blocked() or not upgrade and self.Selected then return false end
 local model=if upgrade then self.Selected else self:Nearest(name)
 if not model then return false end
 local config=model:FindFirstChild('Config')
 local owner=config and config:FindFirstChild('Owner')
 if not owner or owner.Value~=self.Options.Player.Name or not Abilities.Has(config,name) then return false end
 if self.Options.RejectStunned(config) or self.Roster:PendingNow(model) or not Abilities.Ready(model,name) then return false end
 local cost=config:FindFirstChild('AbilityCost')
 local cash=self.Options.Player:FindFirstChild('Cash')
 if name=='Cavalry' and (not cost or not cash or cash.Value<cost.Value) then self.Options.Error('Not enough cash to use this ability!');return false end
 local now=os.clock()
 if self.LastRequest and self.LastRequest.Model==model and now-self.LastRequest.At<0.15 then return false end
 self.LastRequest={Model=model,At=now}
 if name~='Gunslinger' then
  local cd=config:FindFirstChild('BuffCooldown')
  self.Roster:Reserve(model,self.Options.EstimateCooldown and self.Options.EstimateCooldown(model) or cd and cd.Value or 0)
 end
 self.Options.Activate(name,model,not upgrade)
 local sounds=self.Upgrade.Parent and self.Upgrade.Parent:FindFirstChild('Sounds')
 local click=sounds and sounds:FindFirstChild('Click')
 if click and click:IsA('Sound') then click:Play() end
 self.Dirty=true;self:Paint()
 return true
end
function Hotbar:Destroy()
 if self.Destroyed then return end
 rememberedOrder[self.Options.Player.Name]=table.clone(self.Roster.Order)
 self.Destroyed=true
 self:ClearKeyHolds()
 disconnect(self.Connections)
 local models={};for model in self.Bindings do table.insert(models,model) end
 for _,model in models do self:Untrack(model) end
 if self.Motion then self.Motion:Cancel() end
 if self.ScaleMotion then self.ScaleMotion:Cancel() end
 if self.PreviewTween then self.PreviewTween:Cancel() end
 if self.Highlight then self.Highlight:Destroy() end
 if self.Panel then self.Panel.Visible=false;self.Panel.Position=self.Position end
 if self.CreatedScale then self.Scale:Destroy() elseif self.Scale then self.Scale.Scale=self.BaseScale end
 table.clear(self.KeysDown)
end
return Hotbar
