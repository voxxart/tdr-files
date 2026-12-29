-- Client nametag effects. One animator; no replicated animation updates.
local RunService=game:GetService('RunService')
local Workspace=game:GetService('Workspace')
local TextService=game:GetService('TextService')
local Definitions=require(script.Parent.Nametags)
local Effects={}
local records={}
local heartbeat
local elapsed=0
local accumulated=0
local serial=0
local textProperties={'Text','FontFace','TextSize','TextScaled','TextWrapped','TextTruncate','TextXAlignment','TextYAlignment',
 'TextColor3','TextStrokeColor3','LineHeight','RichText','MaxVisibleGraphemes'}
local textKeys={};for _,key in textProperties do textKeys[key]=true end
local function connect(list,signal,fn) local connection=signal:Connect(fn);table.insert(list,connection);return connection end
local function styled(object)
 return object:IsA('UIGradient') or object:IsA('UIStroke') or object:IsA('UITextSizeConstraint') or object:IsA('UIPadding')
end
local function write(record,fn)
 record.Writing=true;local ok,err=pcall(fn);record.Writing=false
 if not ok then warn('Lobby nametag effect: '..tostring(err)) end
end
local function copyText(record)
 local label=record.Label
 for _,layer in record.Layers do
  for _,property in textProperties do layer[property]=label[property] end
  layer.ZIndex=label.ZIndex+3
  layer.TextTransparency=record.TextAlpha;layer.TextStrokeTransparency=record.StrokeAlpha
 end
 for index,noise in record.Noise do noise.ZIndex=label.ZIndex+(if index%4==0 then 4 else 1) end
 if record.Left then
  record.Left.TextColor3=Color3.fromRGB(80,220,255);record.Right.TextColor3=Color3.fromRGB(255,95,185)
  record.Left.TextStrokeTransparency=1;record.Right.TextStrokeTransparency=1
  record.Left.TextTransparency=1-(1-record.TextAlpha)*.28
  record.Right.TextTransparency=record.Left.TextTransparency
  record.Left.ZIndex=label.ZIndex+2;record.Right.ZIndex=label.ZIndex+2
 end
end
local function copyStyles(record)
 record.LayoutDirty=true
 for _,connection in record.StyleConnections do connection:Disconnect() end;table.clear(record.StyleConnections)
 for stroke,alpha in record.Strokes do
  if not stroke:IsDescendantOf(record.Label) then
   if stroke.Parent then write(record,function() stroke.Transparency=alpha end) end
   record.Strokes[stroke]=nil
  end
 end
 for _,layer in record.Layers do for _,child in layer:GetChildren() do child:Destroy() end end
 local copies={}
 local function cloneStyle(source,parent)
  if source:IsA('UIGradient') and not source.Enabled then return end
  -- Build only styling instances; do not copy animation scripts into every letter.
  local copy=source:Clone()
  for _,child in copy:GetChildren() do child:Destroy() end
  if source:IsA('UIStroke') then
   if record.Strokes[source]==nil then record.Strokes[source]=source.Transparency end
   copy.Transparency=record.Strokes[source]
  end
  copy.Parent=parent
  copies[source]=copies[source] or {};table.insert(copies[source],copy)
  for _,child in source:GetChildren() do if styled(child) then cloneStyle(child,copy) end end
 end
 local function watch(source)
  if source:IsA('UIStroke') then
   if record.Strokes[source]==nil then record.Strokes[source]=source.Transparency end
   write(record,function() source.Transparency=1 end)
  end
  connect(record.StyleConnections,source.Changed,function(property)
   if record.Writing then return end
   if property=='Parent' then return end
   if property=='Enabled' then copyStyles(record);return end
   local value=source[property]
   if property=='Transparency' and source:IsA('UIStroke') then
    record.Strokes[source]=value;write(record,function() source.Transparency=1 end)
   end
   for _,copy in copies[source] or {} do if copy.Parent then pcall(function() copy[property]=value end) end end
   if source:IsA('UIPadding') or source:IsA('UITextSizeConstraint') then record.LayoutDirty=true end
  end)
  connect(record.StyleConnections,source.ChildAdded,function(child) if styled(child) then copyStyles(record) end end)
  connect(record.StyleConnections,source.ChildRemoved,function(child) if styled(child) then copyStyles(record) end end)
  for _,child in source:GetChildren() do if styled(child) then watch(child) end end
 end
 for _,source in record.Label:GetChildren() do
  if styled(source) then
   for _,layer in record.Layers do
    if (layer~=record.Left and layer~=record.Right) or source:IsA('UITextSizeConstraint') or source:IsA('UIPadding') then cloneStyle(source,layer) end
   end
   watch(source)
  end
 end
end
local function makeLayer(record,name,parent)
 local copy=Instance.new('TextLabel');copy.Name=name;copy.BackgroundTransparency=1
 copy.Size=UDim2.fromScale(1,1);copy.Position=UDim2.fromOffset(0,0);copy.BorderSizePixel=0
 copy.Active=false;copy.Selectable=false;copy.Visible=false;copy.Parent=parent
 table.insert(record.Layers,copy);return copy
end
local function frame(record,name,parent)
 local object=Instance.new('Frame');object.Name=name;object.BackgroundTransparency=1;object.BorderSizePixel=0
 object.Size=UDim2.fromScale(1,1);object.Active=false;object.Selectable=false;object.Parent=parent
 return object
end
local function clearSlices(record)
 for _,slice in record.Slices do
  local index=table.find(record.Layers,slice.Text);if index then table.remove(record.Layers,index) end
  slice.Frame:Destroy()
 end
 table.clear(record.Slices)
end
-- Font measurements are async and cached, never performed by the render callback.
local metricsCache,metricsOrder,metricsPending={},{},{}
local function measure(text,font,valid)
 local key=tostring(font.Family)..'|'..tostring(font.Weight)..'|'..tostring(font.Style)..'|'..text
 if metricsCache[key] then return metricsCache[key] end
 while metricsPending[key] do if not valid() then return end;task.wait(.05) end
 if metricsCache[key] then return metricsCache[key] end
 if not valid() then return end
 metricsPending[key]=true
 local params
 local ok,result=pcall(function()
  local endings={}
  for _,last in utf8.graphemes(text) do table.insert(endings,last) end
  if #endings==0 or #endings>48 then return end
  params=Instance.new('GetTextBoundsParams');params.Font=font;params.Size=100;params.Width=100000;params.Text=text
  local fullBounds=TextService:GetTextBoundsAsync(params)
  local width=fullBounds.X
  if width<=0 then return end
  local ratios={}
  for index,last in endings do
   if not valid() then return end
   if index==#endings then ratios[index]=1 else
    params.Text=text:sub(1,last)
    ratios[index]=math.clamp(TextService:GetTextBoundsAsync(params).X/width,ratios[index-1] or 0,1)
   end
  end
  return {Ratios=ratios,Count=#endings,Aspect=width/math.max(1,fullBounds.Y)}
 end)
 if params then params:Destroy() end
 metricsPending[key]=nil
 if ok and result then
  metricsCache[key]=result;table.insert(metricsOrder,key)
  if #metricsOrder>128 then metricsCache[table.remove(metricsOrder,1)]=nil end
  return result
 end
end
local function requestMetrics(record)
 if record.MetricsBusy or record.MetricsFailed or record.Metrics or (record.MetricsRetryAt and elapsed<record.MetricsRetryAt) then return end
 record.MetricsBusy=true
 local label=record.Label;local version=record.MetricsVersion
 local text=label.ContentText;local font=label.FontFace
 if text:find('\n',1,true) then record.MetricsFailed=true;record.MetricsBusy=false;return end
 task.spawn(function()
  local function valid() return records[label]==record and record.MetricsVersion==version end
  local result=measure(text,font,valid)
  if records[label]~=record then return end
  record.MetricsBusy=false
  if version==record.MetricsVersion then
   record.Metrics=result;record.LayoutDirty=true
   if not result then
    record.MetricsAttempts=(record.MetricsAttempts or 0)+1
    record.MetricsFailed=record.MetricsAttempts>=4
    record.MetricsRetryAt=elapsed+2^record.MetricsAttempts
   else record.MetricsAttempts=0;record.MetricsRetryAt=nil;record.MetricsFailed=false end
  end
 end)
end
local function bounds(label)
 local size=label.AbsoluteSize;local text=label.TextBounds
 if size.X<=0 or size.Y<=0 or text.X<=0 or text.Y<=0 then return end
 local padding=label:FindFirstChildWhichIsA('UIPadding')
 local left,right,top,bottom=0,0,0,0
 if padding then
  left=padding.PaddingLeft.Scale+padding.PaddingLeft.Offset/size.X;right=padding.PaddingRight.Scale+padding.PaddingRight.Offset/size.X
  top=padding.PaddingTop.Scale+padding.PaddingTop.Offset/size.Y;bottom=padding.PaddingBottom.Scale+padding.PaddingBottom.Offset/size.Y
 end
 local width=math.min(text.X/size.X,math.max(0,1-left-right));local height=math.min(text.Y/size.Y,math.max(0,1-top-bottom))
 local x=if label.TextXAlignment==Enum.TextXAlignment.Left then left elseif label.TextXAlignment==Enum.TextXAlignment.Right then 1-right-width else left+(1-left-right-width)/2
 local y=if label.TextYAlignment==Enum.TextYAlignment.Top then top elseif label.TextYAlignment==Enum.TextYAlignment.Bottom then 1-bottom-height else top+(1-top-bottom-height)/2
 return x,y,width,height
end
local function layout(record)
 local x,y,width,height=bounds(record.Label);if not x then return false end
 local wave=record.Config.Type=='Wave'
 if wave and not record.Metrics then return false end
 if wave and record.Label.TextBounds.X/record.Label.TextBounds.Y<record.Metrics.Aspect*.75 then return false end
 local count=if wave then record.Metrics.Count else math.clamp(math.floor(record.Config.Bands or 7),3,10)
 if #record.Slices~=count then
  clearSlices(record)
  for index=1,count do
   local holder=frame(record,(if wave then 'WaveLetter' else 'GlitchBand')..index,record.Root);holder.ClipsDescendants=true;holder.Visible=false
   local text=makeLayer(record,'Text',holder)
   table.insert(record.Slices,{Frame=holder,Text=text})
  end
  copyText(record);copyStyles(record)
 end
 local margin=math.max(4,(record.Config.Amplitude or 3)+2)
 local previous=0
 for index,slice in record.Slices do
  local finish=if index==count then 1 elseif wave then x+width*record.Metrics.Ratios[index] else y+height*index/count
  local span=finish-previous
  slice.Start=previous;slice.Span=span;slice.Margin=margin
  slice.Frame.Visible=false
  if span>.000001 then
   if wave then
    slice.Frame.Size=UDim2.new(span,0,1,margin*2)
    slice.Frame.Position=UDim2.new(previous,0,0,-margin)
    slice.Text.Size=UDim2.new(1/span,0,1,-margin*2)
    slice.Text.Position=UDim2.new(-previous/span,0,0,margin)
   else
    slice.Frame.Size=UDim2.fromScale(1,span)
    slice.Frame.Position=UDim2.fromScale(0,previous)
    slice.Text.Size=UDim2.fromScale(1,1/span)
    slice.Text.Position=UDim2.fromScale(0,-previous/span)
   end
   slice.Text.Visible=true
  end
  previous=finish
 end
 record.Box={X=x,Y=y,Width=width,Height=height};record.LayoutDirty=false;record.LayoutReady=true
 return true
end
local function rest(record)
 record.Main.Visible=true;record.Main.Position=UDim2.fromOffset(0,0);record.Main.Rotation=0
 if record.Left then record.Left.Visible=false;record.Right.Visible=false end
 for _,slice in record.Slices do slice.Frame.Visible=false end
 for _,noise in record.Noise do noise.Visible=false end
 record.Active=false
end
local function visible(record)
 local label=record.Label
 if not label.Parent or label.Text=='' or record.TextAlpha>=1 then return false end
 local camera=Workspace.CurrentCamera
 local position,size=label.AbsolutePosition,label.AbsoluteSize
 local minX,minY,maxX,maxY=position.X,position.Y,position.X+size.X,position.Y+size.Y
 if size.X<=0 or size.Y<=0 then return false end
 local billboard
 local ancestor=label
 while ancestor do
  if ancestor:IsA('GuiObject') then
   if not ancestor.Visible then return false end
   if ancestor~=label and (ancestor.ClipsDescendants or ancestor:IsA('ScrollingFrame')) then
    local p,s=ancestor.AbsolutePosition,ancestor.AbsoluteSize
    minX=math.max(minX,p.X);minY=math.max(minY,p.Y);maxX=math.min(maxX,p.X+s.X);maxY=math.min(maxY,p.Y+s.Y)
   end
  elseif ancestor:IsA('LayerCollector') then
   if not ancestor.Enabled then return false end
   if ancestor:IsA('BillboardGui') then billboard=ancestor end
  end
  ancestor=ancestor.Parent
 end
 if not label:IsDescendantOf(game) then return false end
 if billboard then
  local anchor=billboard.Adornee or billboard.Parent
  local point
  if anchor and anchor:IsA('Attachment') then point=anchor.WorldPosition
  elseif anchor and anchor:IsA('BasePart') then point=anchor.Position end
  if not point or not camera then return false end
  local limit=if billboard.MaxDistance>0 then math.min(billboard.MaxDistance,140) else 140
  if (camera.CFrame.Position-point).Magnitude>limit then return false end
  local screen,onScreen=camera:WorldToViewportPoint(point)
  return onScreen and screen.Z>0
 end
 if not camera then return true end
 return maxX>math.max(minX,0) and maxY>math.max(minY,0) and minX<camera.ViewportSize.X and minY<camera.ViewportSize.Y
end
local function update(record,time)
 if time>=record.CheckAt then record.CheckAt=time+.15;record.Visible=visible(record) end
 if not record.Visible then if record.Active then rest(record) end;return end
 record.Active=true
 if record.Config.Type=='Wave' then requestMetrics(record) end
 if record.LayoutDirty and not layout(record) then record.LayoutReady=false;rest(record) end
 if not record.LayoutReady then record.Main.Visible=true;return end
 local config=record.Config
 if config.Type=='Wave' then
  record.Main.Visible=false
  local phase=time*(config.Speed or .28)*math.pi*2+record.Phase
  local wavelength=math.max(3,config.Wavelength or 14)
  for index,slice in record.Slices do
   slice.Frame.Visible=slice.Span>.000001
   local offset=math.sin(phase-(index-1)*math.pi*2/wavelength)*(config.Amplitude or 2.6)
   slice.Frame.Position=UDim2.new(slice.Start,0,0,offset-slice.Margin)
  end
 else
  local interval=math.max(1,config.Interval or 3.2)
  local duration=math.clamp(config.Duration or .45,.1,.8)
  local burst=(time+record.Phase)%interval<math.min(duration,interval*.4)
  record.Main.Visible=not burst;record.Left.Visible=burst;record.Right.Visible=burst
  for _,slice in record.Slices do slice.Frame.Visible=burst and slice.Span>.000001 end
  for _,noise in record.Noise do noise.Visible=burst end
  if not burst then record.StaticFrame=nil;return end
  local tick=math.floor(time*16)
  if record.StaticFrame==tick then return end;record.StaticFrame=tick
  local function random(seed) return (math.sin(tick*127.1+seed*311.7+record.Phase)*43758.5453)%1 end
  local strength=config.Amplitude or 3.2
  for index,slice in record.Slices do
   slice.Frame.Position=UDim2.new(0,(random(index)-.5)*2*strength,slice.Start,(random(index+50)-.5)*1.4)
  end
  record.Left.Position=UDim2.fromOffset(-1.6,0);record.Right.Position=UDim2.fromOffset(1.6,0)
  local box=record.Box
  for index,noise in record.Noise do
   local width=box.Width*(.04+random(index+100)*.24)
   noise.Size=UDim2.new(width,0,0,if index%4==0 then 2 else 1)
   noise.Position=UDim2.fromScale(box.X+random(index+200)*math.max(0,box.Width-width),box.Y+random(index+300)*box.Height)
   noise.BackgroundColor3=record.Colors[(index+tick)%#record.Colors+1]
   noise.BackgroundTransparency=1-(1-record.TextAlpha)*(.2+random(index+400)*.35)
  end
 end
end
function Effects.Unbind(label)
 local record=records[label];if not record then return end
 records[label]=nil
 for _,connection in record.Connections do connection:Disconnect() end
 for _,connection in record.StyleConnections do connection:Disconnect() end
 record.Main:Destroy();record.Root:Destroy()
 write(record,function()
   label.TextTransparency=record.TextAlpha;label.TextStrokeTransparency=record.StrokeAlpha
   label.ClipsDescendants=record.Clip
   for stroke,alpha in record.Strokes do if stroke.Parent then stroke.Transparency=alpha end end
 end)
 if not next(records) and heartbeat then heartbeat:Disconnect();heartbeat=nil;accumulated=0 end
end
function Effects.Bind(label,key)
 local definition=Definitions[key];local config=definition and definition.Effect
 if not label:IsA('TextLabel') and not label:IsA('TextButton') then return end
 if records[label] and records[label].Key==key and records[label].Config==config then return end
 Effects.Unbind(label)
 if type(config)~='table' or (config.Type~='Wave' and config.Type~='Glitch') then return end
 serial+=1
 local record={Label=label,Key=key,Config=config,Layers={},Connections={},StyleConnections={},Strokes={},
  TextAlpha=label.TextTransparency,StrokeAlpha=label.TextStrokeTransparency,Clip=label.ClipsDescendants,Phase=serial*.73,CheckAt=0,
  Slices={},Noise={},LayoutDirty=true,MetricsVersion=0}
 records[label]=record
 record.Root=frame(record,'LobbyNametagFragments',label)
 record.Main=makeLayer(record,'LobbyNametagText',label)
 if config.Type=='Glitch' then
  record.Left=makeLayer(record,'LobbyNametagCyan',record.Root);record.Right=makeLayer(record,'LobbyNametagPink',record.Root)
  record.Colors={Color3.fromRGB(25,15,40),Color3.fromRGB(220,232,255),Color3.fromRGB(65,170,215),Color3.fromRGB(150,90,185)}
  for index=1,14 do
   local noise=frame(record,'LobbyStatic'..index,record.Root);noise.Visible=false
   noise.ZIndex=label.ZIndex+(if index%4==0 then 4 else 1);table.insert(record.Noise,noise)
  end
 end
 copyText(record);copyStyles(record);record.Main.Visible=true
 write(record,function() label.TextTransparency=1;label.TextStrokeTransparency=1;label.ClipsDescendants=false end)
 connect(record.Connections,label.Changed,function(property)
  if record.Writing then return end
  if property=='TextTransparency' then record.TextAlpha=label.TextTransparency
  elseif property=='TextStrokeTransparency' then record.StrokeAlpha=label.TextStrokeTransparency
  elseif property=='ClipsDescendants' then
   record.Clip=label.ClipsDescendants;write(record,function() label.ClipsDescendants=false end)
  end
  if property=='Text' or property=='ContentText' or property=='FontFace' or property=='Font' or property=='RichText' then
   record.MetricsVersion+=1;record.Metrics=nil;record.MetricsFailed=nil;record.MetricsAttempts=0;record.MetricsRetryAt=nil;record.LayoutReady=false;record.LayoutDirty=true
   rest(record)
  elseif property=='AbsoluteSize' or property=='TextBounds' or property=='TextXAlignment' or property=='TextYAlignment' or property=='TextSize' or property=='TextScaled' or property=='TextWrapped' then record.LayoutDirty=true end
  if textKeys[property] or property=='Font' or property=='ZIndex' or property=='TextTransparency' or property=='TextStrokeTransparency' then
   copyText(record);record.CheckAt=0
   write(record,function() label.TextTransparency=1;label.TextStrokeTransparency=1 end)
  end
 end)
 connect(record.Connections,label.ChildAdded,function(child) if styled(child) then copyStyles(record) end end)
 connect(record.Connections,label.ChildRemoved,function(child) if styled(child) then copyStyles(record) end end)
 connect(record.Connections,label.Destroying,function() Effects.Unbind(label) end)
 update(record,elapsed)
 if not heartbeat then
  heartbeat=RunService.RenderStepped:Connect(function(delta)
   elapsed+=delta;accumulated+=delta
   if accumulated<1/30 then return end;accumulated=0
   for owner,current in records do
    if not owner.Parent then Effects.Unbind(owner) else update(current,elapsed) end
   end
  end)
 end
end
return Effects
