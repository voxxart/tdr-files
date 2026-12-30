-- Short, bounded toasts. Tween the content inside layout slots so authored layouts never fight the animation.
local Tween=game:GetService('TweenService')
local Notifications={}
Notifications.__index=Notifications
local MAX_VISIBLE=5
local ENTER=.22
local HOLD=3
local EXIT=.18
function Notifications.new(gui)
 local self=setmetatable({Gui=gui,Entries={},Seen={},SeenOrder={},Serial=0},Notifications)
 self:Prepare()
 return self
end
function Notifications:Remove(entry)
 if entry.Removed then return end
 entry.Removed=true
 if entry.Delay then task.cancel(entry.Delay);entry.Delay=nil end
 for _,tween in entry.Tweens do tween:Cancel();tween:Destroy() end
 table.clear(entry.Tweens)
 entry.Slot:Destroy()
 local index=table.find(self.Entries,entry);if index then table.remove(self.Entries,index) end
end
function Notifications:Clear()
 while #self.Entries>0 do self:Remove(self.Entries[1]) end
end
function Notifications:Prepare()
 local root=self.Gui:FindFirstChild('Notifications')
 if root~=self.Root then
  self:Clear()
  if self.Layout then self.Layout:Destroy();self.Layout=nil end
  self.Root=root
 end
 if not root then return end
 for _,name in {'Join','Message','Error'} do
  local template=root:FindFirstChild(name)
  if template and template:IsA('GuiObject') then template.Visible=false end
 end
 return root
end
function Notifications:Animate(entry,object,seconds,direction,properties)
 local tween=Tween:Create(object,TweenInfo.new(seconds,Enum.EasingStyle.Quad,direction),properties)
 table.insert(entry.Tweens,tween);tween:Play()
end
function Notifications:Show(kind,message,id)
 if self.Dead or type(message)~='string' or (kind~='Join' and kind~='Message' and kind~='Error') then return false end
 local root=self:Prepare()
 local template=root and root:FindFirstChild(kind)
 if not template or not template:IsA('GuiObject') then return false end
 if id and self.Seen[id] then return true end
 local copy=template:Clone()
 local label=copy:FindFirstChild('Main')
 if not label or not label:IsA('TextLabel') then copy:Destroy();return false end
 if id then
  self.Seen[id]=true;table.insert(self.SeenOrder,id)
  if #self.SeenOrder>64 then self.Seen[table.remove(self.SeenOrder,1)]=nil end
 end
 if not root:FindFirstChildWhichIsA('UIListLayout') and not root:FindFirstChildWhichIsA('UIGridLayout') then
  local layout=Instance.new('UIListLayout');layout.SortOrder=Enum.SortOrder.LayoutOrder
  layout.Padding=UDim.new(0,6);layout.Parent=root;self.Layout=layout
 end
 while #self.Entries>=MAX_VISIBLE do self:Remove(self.Entries[1]) end
 self.Serial+=1
 local slot=Instance.new('CanvasGroup');slot.Name='PartyNotification'..self.Serial
 slot.Size=template.Size;slot.BackgroundTransparency=1;slot.GroupTransparency=1
 slot.ZIndex=template.ZIndex;slot.LayoutOrder=self.Serial;slot.Parent=root
 label.Text=message
 copy.AnchorPoint=Vector2.zero;copy.Position=UDim2.fromOffset(0,12);copy.Size=UDim2.fromScale(1,1)
 copy.Visible=true;copy.Parent=slot;root.Visible=true
 local entry={Slot=slot,Content=copy,Tweens={}}
 table.insert(self.Entries,entry)
 self:Animate(entry,slot,ENTER,Enum.EasingDirection.Out,{GroupTransparency=0})
 self:Animate(entry,copy,ENTER,Enum.EasingDirection.Out,{Position=UDim2.fromOffset(0,0)})
 entry.Delay=task.delay(ENTER+HOLD,function()
  entry.Delay=nil
  if entry.Removed then return end
  if self.Dead or not slot.Parent then self:Remove(entry);return end
  for _,tween in entry.Tweens do tween:Destroy() end
  table.clear(entry.Tweens)
  self:Animate(entry,slot,EXIT,Enum.EasingDirection.In,{GroupTransparency=1})
  self:Animate(entry,copy,EXIT,Enum.EasingDirection.In,{Position=UDim2.fromOffset(0,-8)})
  entry.Delay=task.delay(EXIT,function() entry.Delay=nil;self:Remove(entry) end)
 end)
 local sounds=self.Gui:FindFirstChild('Sounds')
 local sound=sounds and sounds:FindFirstChild(if kind=='Error' then 'Error' else 'Join')
 if sound and sound:IsA('Sound') then sound.TimePosition=0;sound:Play() end
 return true
end
function Notifications:Destroy()
 if self.Dead then return end
 self.Dead=true;self:Clear()
 if self.Layout then self.Layout:Destroy();self.Layout=nil end
 table.clear(self.Seen);table.clear(self.SeenOrder)
end
return Notifications
