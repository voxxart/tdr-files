local Tween=game:GetService('TweenService')
local Motion={};Motion.__index=Motion
function Motion.new(panel,openPosition,closedPosition)
 local self=setmetatable({Panel=panel,OpenPosition=openPosition,ClosedPosition=closedPosition,Connections={},Tweens={},Buttons={}},Motion)
 local function bind(button)
  if not button:IsA('GuiButton') or self.Buttons[button] then return end
  -- Authored hover handlers retain control of their own buttons.
  if button:FindFirstChild('HoverAnims') or (button.Parent and button.Parent:FindFirstChild('HoverAnims')) then return end
  local scale=button:FindFirstChildWhichIsA('UIScale')
  local created=not scale
  if not scale then scale=Instance.new('UIScale');scale.Name='UpgradeButtonMotion';scale.Parent=button end
  local record={Scale=scale,Base=scale.Scale,Created=created,Hover=false,Pressed=false,Connections={}}
  self.Buttons[button]=record
  local function update()
   if self.Destroyed or not scale.Parent then return end
   local blocked=not button.Active or not button.Interactable or not button.Visible
   for _,name in {'Disabled','Locked','Cooldown'} do
    local overlay=button:FindFirstChild(name)
    if overlay and overlay.Visible then blocked=true end
   end
   if blocked then record.Hover=false;record.Pressed=false end
   self:Tween(scale,{Scale=record.Base*(if record.Pressed then 0.96 elseif record.Hover then 1.025 else 1)},0.12)
  end
  for _,property in {'Active','Interactable','Visible'} do
   table.insert(record.Connections,button:GetPropertyChangedSignal(property):Connect(update))
  end
  for _,name in {'MouseEnter','SelectionGained'} do table.insert(record.Connections,button[name]:Connect(function() record.Hover=true;update() end)) end
  for _,name in {'MouseLeave','SelectionLost'} do table.insert(record.Connections,button[name]:Connect(function() record.Hover=false;record.Pressed=false;update() end)) end
  table.insert(record.Connections,button.InputBegan:Connect(function(input)
   if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then record.Pressed=true;update() end
  end))
  table.insert(record.Connections,button.InputEnded:Connect(function() record.Pressed=false;update() end))
  table.insert(record.Connections,button.Destroying:Connect(function()
   local tween=self.Tweens[scale];if tween then tween:Cancel();self.Tweens[scale]=nil end
   for _,connection in record.Connections do connection:Disconnect() end
   table.clear(record.Connections)
   self.Buttons[button]=nil
  end))
 end
 for _,object in panel:GetDescendants() do bind(object) end
 table.insert(self.Connections,panel.DescendantAdded:Connect(bind))
 return self
end
function Motion:Tween(object,goal,duration,style)
 if self.Destroyed then return end
 local old=self.Tweens[object];if old then old:Cancel() end
 local tween=Tween:Create(object,TweenInfo.new(duration,style or Enum.EasingStyle.Quad,Enum.EasingDirection.Out),goal)
 self.Tweens[object]=tween
 tween.Completed:Once(function() if self.Tweens[object]==tween then self.Tweens[object]=nil end end)
 tween:Play()
end
function Motion:Show(open,identity)
 if self.Open==open and self.Identity==identity then return end
 self.Open=open;self.Identity=identity
 self:Tween(self.Panel,{Position=if open then self.OpenPosition else self.ClosedPosition},if open then 0.24 else 0.17,Enum.EasingStyle.Quint)
end
function Motion:Upgrade()
 local button=self.Panel:FindFirstChild('Upgrade')
 local record=button and self.Buttons[button]
 if not record then return end
 self.Pulse=(self.Pulse or 0)+1;local pulse=self.Pulse
 self:Tween(record.Scale,{Scale=record.Base*1.055},0.1)
 task.delay(0.1,function()
  if not self.Destroyed and self.Pulse==pulse and record.Scale.Parent then
   self:Tween(record.Scale,{Scale=record.Base},0.18)
  end
 end)
end
function Motion:Destroy()
 self.Destroyed=true
 for _,connection in self.Connections do connection:Disconnect() end
 for _,tween in self.Tweens do tween:Cancel() end
 for _,record in self.Buttons do
  for _,connection in record.Connections do connection:Disconnect() end
  if record.Scale.Parent then if record.Created then record.Scale:Destroy() else record.Scale.Scale=record.Base end end
 end
 table.clear(self.Connections);table.clear(self.Tweens);table.clear(self.Buttons)
end
return Motion
