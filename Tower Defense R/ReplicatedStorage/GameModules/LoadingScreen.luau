-- Milestone progress and a short diagonal transparency wipe; no idle frame worker.
local TweenService=game:GetService('TweenService')
local Loading={}
Loading.__index=Loading
local OPAQUE=NumberSequence.new(0)
local CLEAR=NumberSequence.new(1)
local FEATHER=.06
local function isText(object)
 return object:IsA('TextLabel') or object:IsA('TextButton') or object:IsA('TextBox')
end
local function restore(records)
 for _,record in records do
  if record.Created then record.Gradient:Destroy()
  else
   record.Gradient.Rotation=record.Rotation
   record.Gradient.Transparency=record.Transparency
   record.Gradient.Offset=record.Offset
   record.Gradient.Enabled=record.Enabled
  end
 end
 table.clear(records)
end
function Loading.new(screen)
 local self=setmetatable({Screen=screen,Progress=0,Records={},Done=false,Destroyed=false},Loading)
 if not screen then return self end -- Keep startup functional if the optional UI is absent.
 local loadingBar=screen:FindFirstChild('LoadingBar')
 local background=loadingBar and loadingBar:FindFirstChild('Background')
 self.Label=background and background:FindFirstChild('progress')
 self.Bar=(background and background:FindFirstChild('Bar')) or (loadingBar and loadingBar:FindFirstChild('Bar'))
 if self.Bar and self.Bar:IsA('GuiObject') then self.BarSize=self.Bar.Size else self.Bar=nil end
 screen.Visible=true
 self:SetProgress(0)
 return self
end
function Loading:SetProgress(value)
 if self.Destroyed or self.Done then return end
 local percent=math.max(self.Progress,math.clamp(math.floor(value),0,100))
 self.Progress=percent
 if self.Label and isText(self.Label) then self.Label.Text=tostring(percent)..'%' end
 if self.Bar then
  local full=self.BarSize
  self.Bar.Size=UDim2.new(percent/100,0,full.Y.Scale,full.Y.Offset)
 end
end
local function recordVisual(records,object,geometry,origin,size)
 local dimensions=geometry.AbsoluteSize
 if dimensions.X<=0 or dimensions.Y<=0 then return end
 local gradient=object:FindFirstChildWhichIsA('UIGradient')
 local created=not gradient
 if created then gradient=Instance.new('UIGradient');gradient.Name='LoadingWipe';gradient.Parent=object end
 local angle=math.rad(geometry.AbsoluteRotation)
 local nx,ny=1/(2*size.X),-1/(2*size.Y)
 local localX=nx*math.cos(angle)+ny*math.sin(angle)
 local localY=-nx*math.sin(angle)+ny*math.cos(angle)
 local center=geometry.AbsolutePosition+dimensions/2-origin
 local midpoint=.5+center.X*nx+center.Y*ny
 local span=math.abs(localX)*dimensions.X+math.abs(localY)*dimensions.Y
 table.insert(records,{Gradient=gradient,Created=created,Rotation=gradient.Rotation,Transparency=gradient.Transparency,
  Offset=gradient.Offset,Enabled=gradient.Enabled,Base=if gradient.Enabled then gradient.Transparency else OPAQUE,
  WipeRotation=math.deg(math.atan2(localY,localX)),
  Minimum=midpoint-span/2,Span=span})
end
local function sample(sequence,time)
 local points=sequence.Keypoints
 for i=2,#points do
  local a,b=points[i-1],points[i]
  if time<=b.Time then return a.Value+(b.Value-a.Value)*(time-a.Time)/(b.Time-a.Time) end
 end
 return points[#points].Value
end
local function applyWipe(records,progress)
 local threshold=1+FEATHER/2-(1+FEATHER)*progress
 for _,record in records do
  local lower=(threshold-FEATHER/2-record.Minimum)/record.Span
  local upper=(threshold+FEATHER/2-record.Minimum)/record.Span
  local state=if lower>=1 then 'visible' elseif upper<=0 then 'hidden' else 'edge'
  if state~=record.State or state=='edge' then
   record.State=state
   local gradient=record.Gradient
   if state=='visible' then
    gradient.Transparency=record.Transparency;gradient.Rotation=record.Rotation
    gradient.Offset=record.Offset;gradient.Enabled=record.Enabled
   elseif state=='hidden' then gradient.Enabled=true;gradient.Transparency=CLEAR
   else
    gradient.Enabled=true;gradient.Offset=Vector2.zero;gradient.Rotation=record.WipeRotation
    local times={0,1}
    if lower>0 and lower<1 then table.insert(times,lower) end
    if upper>0 and upper<1 then table.insert(times,upper) end
    -- Respect authored transparency while keeping within NumberSequence's keypoint limit.
    local original=record.Base.Keypoints
    for i=2,math.min(#original-1,17) do table.insert(times,original[i].Time) end
    table.sort(times)
    local points={};local previous=-1
    for _,time in times do
     if time>previous then
      local mask=math.clamp((time-lower)/(upper-lower),0,1)
      table.insert(points,NumberSequenceKeypoint.new(time,1-(1-sample(record.Base,time))*(1-mask)))
      previous=time
     end
    end
    gradient.Transparency=NumberSequence.new(points)
   end
  end
 end
end
function Loading:Finish()
 if self.Destroyed or self.Done then return end
 -- Another character may arrive during the exit; only one wipe runs.
 if self.Tween then self.Tween.Completed:Wait();return end
 self:SetProgress(100)
 local screen=self.Screen
 if not screen or not screen.Parent then self.Done=true;return end
 local size=screen.AbsoluteSize
 if size.X<=0 or size.Y<=0 then screen.Visible=false;self.Done=true;return end
 local objects=screen:GetDescendants();table.insert(objects,screen)
 for _,object in objects do
  if object:IsA('GuiObject') and object.Visible then recordVisual(self.Records,object,object,screen.AbsolutePosition,size)
  elseif object:IsA('UIStroke') and object.Enabled and object.Parent:IsA('GuiObject') then
   recordVisual(self.Records,object,object.Parent,screen.AbsolutePosition,size)
  end
 end
 local clock=Instance.new('NumberValue')
 self.Clock=clock
 self.Connection=clock:GetPropertyChangedSignal('Value'):Connect(function() applyWipe(self.Records,clock.Value) end)
 local tween=TweenService:Create(clock,TweenInfo.new(.75,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,0,false,.12),{Value=1})
 self.Tween=tween
 tween:Play()
 tween.Completed:Wait()
 if self.Destroyed then return end
 screen.Visible=false
 self.Done=true
 self.Connection:Disconnect();self.Connection=nil
 restore(self.Records)
 clock:Destroy();self.Clock=nil
 tween:Destroy();self.Tween=nil
end
function Loading:Destroy()
 if self.Destroyed then return end
 self.Destroyed=true
 if self.Connection then self.Connection:Disconnect();self.Connection=nil end
 if self.Tween then self.Tween:Cancel();self.Tween:Destroy();self.Tween=nil end
 if self.Clock then self.Clock:Destroy();self.Clock=nil end
 restore(self.Records)
end
return Loading
