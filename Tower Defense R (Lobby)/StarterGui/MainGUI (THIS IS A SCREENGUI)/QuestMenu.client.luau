local Rep=game:GetService('ReplicatedStorage')
local TweenService=game:GetService('TweenService')
local gui=script:FindFirstAncestorWhichIsA('ScreenGui') or script.Parent
local menu=gui:WaitForChild('QuestMenu')
local quests=menu:WaitForChild('Quests')
local daily=quests:FindFirstChild('Daily') or quests
local weekly=quests:FindFirstChild('Weekly') or daily
local achievements=menu:WaitForChild('Achievements')
local request=Rep:WaitForChild('QuestRequest')
local stateEvent=Rep:WaitForChild('QuestState')
local connections={}
local cards={}
local alive=true
local state
local requesting=false
local function connect(signal,fn) local c=signal:Connect(fn);table.insert(connections,c);return c end
local function button(object)
 if not object then return nil end
 return if object:IsA('GuiButton') then object else object:FindFirstChildWhichIsA('GuiButton',true)
end
local function label(object,text)
 if not object then return end
 local target=if object:IsA('TextLabel') or object:IsA('TextButton') then object else object:FindFirstChildWhichIsA('TextLabel',true)
 if target then target.Text=tostring(text) end
end
local function stopPulse(record)
 if record.Pulse then record.Pulse:Cancel();record.Pulse=nil;record.Scale.Scale=record.Base end
end
local function destroy(record)
 stopPulse(record)
 if record.Click then record.Click:Disconnect() end
 record.Frame:Destroy()
end
local function showPage(achievementPage)
 daily.Visible=not achievementPage
 if weekly~=daily then weekly.Visible=not achievementPage end
 achievements.Visible=achievementPage
end
local function notification(text)
 local sounds=gui:FindFirstChild('Sounds');local errorSound=sounds and sounds:FindFirstChild('Error')
 if errorSound and errorSound:IsA('Sound') then errorSound:Play() end
 warn(text)
end
local render
local function invoke(action,kind,id,period)
 local ok,result=pcall(request.InvokeServer,request,action,kind,id,period)
 if not alive then return end
 if ok and type(result)=='table' then
  if result.State then state=result.State;render() end
  if action=='Claim' and result.Error then notification(result.Error) end
 elseif action=='Claim' then notification('Unable to claim. Please try again.') end
end
local function container(kind)
 return if kind=='Achievements' then achievements elseif kind=='Weekly' then weekly else daily
end
local function create(kind,row,key)
 local parent=container(kind)
 local template=parent:FindFirstChild('Template') or quests:FindFirstChild('Template')
 if not template then warn('QuestMenu: missing Template for '..kind);return nil end
 template.Visible=false
 local frame=template:Clone();frame.Name=row.Id;frame.Visible=true;frame.Parent=parent
 local record={Frame=frame,Row=row,Kind=kind}
 local claim=button(frame:FindFirstChild('Claim'))
 record.Button=claim
 if claim then
  local scale=claim:FindFirstChildWhichIsA('UIScale')
  if not scale then scale=Instance.new('UIScale');scale.Parent=claim end
  record.Scale=scale;record.Base=scale.Scale
  record.Click=claim.Activated:Connect(function()
   if record.Busy or not record.Row.Ready then return end
   record.Busy=true;claim.Interactable=false
   local current=record.Row
   invoke('Claim',kind,current.Id,current.Period)
   record.Busy=false
   if alive and record.Frame.Parent then render() end
  end)
 end
 cards[key]=record
 return record
end
render=function()
 if not menu.Visible or not state then return end
 local wanted={}
 for _,kind in {'Daily','Weekly','Achievements'} do
  for _,row in state[kind] or {} do
   local key=kind..':'..tostring(row.Period)..':'..row.Id
   wanted[key]=true
   local record=cards[key] or create(kind,row,key)
   if not record then continue end
   record.Row=row
   local frame=record.Frame
   local progress=if row.Goal<100 then '('..row.Progress..' / '..row.Goal..')' else '('..math.round(row.Progress/row.Goal*100)..'%)'
   local quest=frame:FindFirstChild('Quest') or frame:FindFirstChild('QuestName')
   label(quest,row.QuestRequirement..' '..progress)
   if quest and quest:IsA('TextLabel') then quest.TextColor3=if row.Ready or row.Claimed then Color3.fromRGB(85,255,127) else Color3.new(1,1,1) end
   label(frame:FindFirstChild('Title'),(if kind=='Achievements' then '' else kind..' - ')..row.Id)
   local completed=frame:FindFirstChild('Completed') or frame:FindFirstChild('Competed')
   if completed then completed.Visible=row.Claimed end
   local rewards=frame:FindFirstChild('Rewards')
   if rewards then
    for _,object in rewards:GetChildren() do if object:IsA('GuiObject') then object.Visible=false end end
    for i,name in row.Rewards do
     local reward=rewards:FindFirstChild(name)
     if reward then reward.Visible=true;label(reward:FindFirstChild('Amount') or reward,row.RewardInputs[i]) end
    end
   end
   if kind=='Achievements' then
    local difficulty=frame:FindFirstChild('Difficulty')
    for i,name in {'One','Two','Three'} do
     local star=difficulty and difficulty:FindFirstChild(name)
     if star then star.ImageColor3=if i<=(row.Difficulty or 1) then Color3.new(1,1,1) else Color3.fromRGB(68,68,68) end
    end
   else
    for _,owner in {frame:FindFirstChild('UIStroke'),frame:FindFirstChild('UIShadow') or frame:FindFirstChild('Shadow')} do
     if owner then for _,gradient in owner:GetDescendants() do if gradient:IsA('UIGradient') then gradient.Enabled=gradient.Name==row.Difficulty end end end
    end
   end
   local background=frame:FindFirstChild('BackGround') or frame:FindFirstChild('Background')
   if background then
    local bar=background:FindFirstChild('ProgressBar');if bar then bar.Size=UDim2.fromScale(math.clamp(row.Progress/row.Goal,0,1),1) end
    label(background:FindFirstChild('Exp'),row.Progress);label(background:FindFirstChild('Exp1'),row.Goal)
   end
   if record.Button then
    record.Button.Active=row.Ready and not record.Busy;record.Button.Interactable=record.Button.Active
    if row.Ready and not record.Pulse then
     record.Pulse=TweenService:Create(record.Scale,TweenInfo.new(.65,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{Scale=record.Base*1.05});record.Pulse:Play()
    elseif not row.Ready then stopPulse(record) end
   end
  end
 end
 for key,record in cards do if not wanted[key] then destroy(record);cards[key]=nil end end
end
for _,parent in {daily,weekly,quests,achievements} do local template=parent:FindFirstChild('Template');if template then template.Visible=false end end
local dailyButton=if quests:IsA('GuiButton') then quests else button(quests:FindFirstChild('Button'))
if dailyButton then connect(dailyButton.Activated,function() showPage(false) end) end
connect(button(menu:WaitForChild('AchievementsButton')).Activated,function() showPage(true) end)
connect(button(menu:WaitForChild('Close')).Activated,function() menu.Visible=false end)
local function visibility()
 if menu.Visible then
  showPage(false);render();task.spawn(invoke,'Snapshot')
 else
  for _,record in cards do stopPulse(record) end
  task.spawn(invoke,'Close')
 end
end
connect(menu:GetPropertyChangedSignal('Visible'),visibility)
connect(stateEvent.OnClientEvent,function(nextState) state=nextState;render() end)
-- Existing menu-opening code only needs to set GUI.QuestMenu.Visible=true.
showPage(false)
if menu.Visible then visibility() end
script.Destroying:Connect(function()
 alive=false
 for _,c in connections do c:Disconnect() end
 for _,record in cards do destroy(record) end
 task.spawn(function() pcall(request.InvokeServer,request,'Close') end)
end)
