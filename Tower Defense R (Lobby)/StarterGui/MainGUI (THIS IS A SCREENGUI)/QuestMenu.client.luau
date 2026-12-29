local Rep=game:GetService('ReplicatedStorage')
local TweenService=game:GetService('TweenService')
local crateDefinitions=require(Rep:WaitForChild('GameModules'):WaitForChild('CrateDefinitions'))
local gui=script:FindFirstAncestorWhichIsA('ScreenGui') or script.Parent
local menu=gui:WaitForChild('QuestMenu')
local quests=menu:WaitForChild('Quests')
local daily=quests:WaitForChild('Daily')
local questCards=daily:WaitForChild('Quests')
local achievements=menu:WaitForChild('Achievements')
local request=Rep:WaitForChild('QuestRequest')
local stateEvent=Rep:WaitForChild('QuestState')
local connections={}
local cards={}
local alive=true
local state
local requesting=false
local function connect(signal,fn) local c=signal:Connect(fn);table.insert(connections,c);return c end
local buttons=gui:FindFirstChild('Buttons')
local questButton=buttons and buttons:FindFirstChild('Quests')
local indicator=questButton and questButton:FindFirstChild('Indicator')
if indicator and not indicator:IsA('GuiObject') then indicator=nil end
local indicatorScale,indicatorBase,indicatorPulse,ownedIndicatorScale
local indicatorReady=false
if indicator then
 indicator.Visible=false
 indicatorScale=indicator:FindFirstChildWhichIsA('UIScale')
 if not indicatorScale then indicatorScale=Instance.new('UIScale');indicatorScale.Parent=indicator;ownedIndicatorScale=true end
 indicatorBase=indicatorScale.Scale
end
local function stopIndicatorPulse()
 if indicatorPulse then indicatorPulse:Cancel();indicatorPulse:Destroy();indicatorPulse=nil end
 if indicatorScale and indicatorScale.Parent then indicatorScale.Scale=indicatorBase end
end
local function updateIndicator(ready)
 indicatorReady=ready==true
 if not indicator then return end
 indicator.Visible=indicatorReady
 local visible=gui.Enabled~=false and buttons.Visible~=false and questButton.Visible~=false
 if indicatorReady and visible then
  if not indicatorPulse then
   indicatorPulse=TweenService:Create(indicatorScale,TweenInfo.new(.75,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{Scale=indicatorBase*1.12})
   indicatorPulse:Play()
  end
 else stopIndicatorPulse() end
end
local function readyInState(nextState)
 for _,kind in {'Daily','Weekly','Achievements'} do
  for _,row in nextState[kind] or {} do if row.Ready and not row.Claimed then return true end end
 end
 return false
end
if indicator then
 local function visibilityChanged() updateIndicator(indicatorReady) end
 connect(gui:GetPropertyChangedSignal('Enabled'),visibilityChanged)
 connect(buttons:GetPropertyChangedSignal('Visible'),visibilityChanged)
 connect(questButton:GetPropertyChangedSignal('Visible'),visibilityChanged)
end
local function button(object)
 if not object then return nil end
 return if object:IsA('GuiButton') then object else object:FindFirstChildWhichIsA('GuiButton',true)
end
local function label(object,text)
 if not object then return end
 local target=if object:IsA('TextLabel') or object:IsA('TextButton') then object else object:FindFirstChildWhichIsA('TextLabel',true)
 if target then target.Text=tostring(text) end
end
local function resetCountdown(deadline,now,weekly)
 local remaining=math.max(0,math.ceil((deadline or now)-now))
 local seconds=remaining%60
 local minutes=math.floor(remaining/60)%60
 local hours=math.floor(remaining/3600)
 if weekly then
  return string.format('%02d:%02d:%02d:%02d',math.floor(hours/24),hours%24,minutes,seconds)
 end
 return string.format('%02d:%02d:%02d',hours,minutes,seconds)
end
local function updateTimers()
 if not menu.Visible or not daily.Visible or not state then return end
 local now=workspace:GetServerTimeNow()
 local dailyText=resetCountdown(state.DailyEnd,now,false)
 local weeklyText=resetCountdown(state.WeeklyEnd,now,true)
 for _,record in cards do
  if record.Kind~='Achievements' then
   label(record.Frame:FindFirstChild('Title'),if record.Kind=='Weekly' then weeklyText else dailyText)
  end
 end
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
  if result.Ready~=nil then updateIndicator(result.Ready==true) end
  if result.State then state=result.State;updateIndicator(readyInState(state));render() end
  if action=='Claim' then
   if result.Success==true then
    local sounds=gui:FindFirstChild('Sounds')
    local confetti=sounds and sounds:FindFirstChild('Confetti')
    if confetti and confetti:IsA('Sound') then confetti:Play() end
   elseif result.Error then notification(result.Error) end
  end
 elseif action=='Claim' then notification('Unable to claim. Please try again.') end
end
local function container(kind)
 return if kind=='Achievements' then achievements else questCards
end
local function create(kind,row,key)
 local parent=container(kind)
 local template=parent:FindFirstChild('Template')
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
  for index,row in state[kind] or {} do
   local key=kind..':'..tostring(row.Period)..':'..row.Id
   wanted[key]=true
   local record=cards[key] or create(kind,row,key)
   if not record then continue end
   record.Row=row
   record.Frame.LayoutOrder=if kind=='Weekly' then 4 else index
   local frame=record.Frame
   local progress=if row.Goal<100 then '('..row.Progress..' / '..row.Goal..')' else '('..math.round(row.Progress/row.Goal*100)..'%)'
   local quest=frame:FindFirstChild('Quest') or frame:FindFirstChild('QuestName')
   local description=row.QuestRequirement..' '..progress
   local area=frame:FindFirstChild('Rewards')
   if not (area and area:FindFirstChild('Crate')) then
    for i,name in row.Rewards do
     if name=='Crate' then
      local id=row.RewardInputs[i];local definition=crateDefinitions[id]
      description..='\n+1 '..(definition and definition.DisplayName or id)..' crate'
     end
    end
   end
   label(quest,description)
   if quest and quest:IsA('TextLabel') then quest.TextColor3=if row.Ready or row.Claimed then Color3.fromRGB(85,255,127) else Color3.new(1,1,1) end
   if kind=='Achievements' then label(frame:FindFirstChild('Title'),row.Id) end
   local completed=frame:FindFirstChild('Completed') or frame:FindFirstChild('Competed')
   if completed then completed.Visible=row.Claimed end
   local rewards=frame:FindFirstChild('Rewards')
   if rewards then
    for _,object in rewards:GetChildren() do if object:IsA('GuiObject') then object.Visible=false end end
    for i,name in row.Rewards do
     local reward=rewards:FindFirstChild(name)
     if reward then
      reward.Visible=true
      if name=='Crate' then
       local id=row.RewardInputs[i];local definition=crateDefinitions[id]
       label(reward:FindFirstChild('Amount') or reward,definition and definition.DisplayName or id)
       label(reward:FindFirstChild('CrateName'),definition and definition.DisplayName or id)
       local image=reward:FindFirstChild('Icon')
       local asset=definition and tostring(definition.IconID or '') or ''
       if image and (image:IsA('ImageLabel') or image:IsA('ImageButton')) and asset~='' then
        image.Image=if asset:match('^%d+$') then 'rbxassetid://'..asset else asset
       end
      else label(reward:FindFirstChild('Amount') or reward,row.RewardInputs[i]) end
     end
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
 updateTimers()
end
for _,parent in {questCards,achievements} do local template=parent:FindFirstChild('Template');if template then template.Visible=false end end
local dailyButton=button(menu:WaitForChild('QuestButton'))
if dailyButton then connect(dailyButton.Activated,function() showPage(false);updateTimers() end) end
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
connect(stateEvent.OnClientEvent,function(nextState)
 if type(nextState)~='table' then return end
 if nextState.Ready~=nil then updateIndicator(nextState.Ready==true)
 else state=nextState;updateIndicator(readyInState(state));render() end
end)
-- Existing menu-opening code only needs to set GUI.QuestMenu.Visible=true.
showPage(false)
if menu.Visible then visibility() else task.spawn(invoke,'Watch') end
-- One worker for all cards; no per-card loops or requests for ticking labels.
local timerTask=task.spawn(function()
 while alive do
  task.wait(1)
  if alive then updateTimers() end
 end
end)
script.Destroying:Connect(function()
 alive=false
 stopIndicatorPulse()
 if indicator then indicator.Visible=false end
 if ownedIndicatorScale then indicatorScale:Destroy() end
 task.cancel(timerTask)
 for _,c in connections do c:Disconnect() end
 for _,record in cards do destroy(record) end
 task.spawn(function() pcall(request.InvokeServer,request,'Unwatch') end)
end)
