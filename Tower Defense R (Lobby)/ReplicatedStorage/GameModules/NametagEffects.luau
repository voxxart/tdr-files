-- Lobby-only cosmetic trial. One client animator; no replicated animation updates.
local RunService=game:GetService('RunService')
local Workspace=game:GetService('Workspace')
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
  layer.ZIndex=label.ZIndex+(if layer==record.Main then 2 else 1)
 end
 record.Main.TextTransparency=record.TextAlpha
 record.Main.TextStrokeTransparency=record.StrokeAlpha
 if record.Left then
  record.Left.TextColor3=Color3.fromRGB(80,220,255);record.Right.TextColor3=Color3.fromRGB(255,95,185)
  record.Left.TextStrokeTransparency=1;record.Right.TextStrokeTransparency=1
  record.Left.TextTransparency=1-(1-record.TextAlpha)*.35
  record.Right.TextTransparency=record.Left.TextTransparency
 end
end
local function pruneStyles(object)
 for _,child in object:GetChildren() do
  if styled(child) then pruneStyles(child) else child:Destroy() end
 end
end
local function copyStyles(record)
 for _,connection in record.StyleConnections do connection:Disconnect() end;table.clear(record.StyleConnections)
 for _,layer in record.Layers do for _,child in layer:GetChildren() do child:Destroy() end end
 local function mirror(source,copy)
  if source:IsA('UIStroke') then
   if record.Strokes[source]==nil then record.Strokes[source]=source.Transparency end
   copy.Transparency=record.Strokes[source]
   write(record,function() source.Transparency=1 end)
  end
  connect(record.StyleConnections,source.Changed,function(property)
   if record.Writing or not copy.Parent then return end
   if property=='Transparency' and source:IsA('UIStroke') then
    record.Strokes[source]=source.Transparency;copy.Transparency=source.Transparency
    write(record,function() source.Transparency=1 end)
   elseif property~='Parent' then pcall(function() copy[property]=source[property] end) end
  end)
  connect(record.StyleConnections,source.ChildAdded,function(child) if styled(child) then copyStyles(record) end end)
  connect(record.StyleConnections,source.ChildRemoved,function(child) if styled(child) then copyStyles(record) end end)
  for _,child in source:GetChildren() do
   local other=copy:FindFirstChild(child.Name)
   if other and styled(child) then mirror(child,other) end
  end
 end
 for _,source in record.Label:GetChildren() do
  if styled(source) then
   local copy=source:Clone();pruneStyles(copy);copy.Parent=record.Main;mirror(source,copy)
   if source:IsA('UITextSizeConstraint') or source:IsA('UIPadding') then
    for _,layer in {record.Left,record.Right} do if layer then local copy=source:Clone();pruneStyles(copy);copy.Parent=layer end end
   end
  end
 end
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
 if not record.Visible then
  -- Distant/hidden labels stay readable at rest; only animation is culled.
  if record.Active then
   record.Main.Position=UDim2.fromOffset(0,0);record.Main.Rotation=0
   if record.Left then record.Left.Visible=false;record.Right.Visible=false end
   record.Active=false
  end
  return
 end
 local config=record.Config;local main=record.Main
 local canShift=record.Label.AutomaticSize==Enum.AutomaticSize.None
 record.Active=true
 main.Visible=true
 if config.Type=='Wave' then
  local phase=time*(config.Speed or 1.1)*math.pi*2+record.Phase
  main.Position=UDim2.fromOffset(0,if canShift then math.sin(phase)*(config.Amplitude or 1.8) else 0)
  main.Rotation=math.sin(phase+.45)*(config.Rotation or .35)
 else
  local interval=math.max(.5,config.Interval or 3)
  local duration=math.clamp(config.Duration or .1,.03,.2)
  local phase=(time+record.Phase)%interval
  local burst=phase<duration
  record.Left.Visible=burst;record.Right.Visible=burst
  if burst then
   local frame=math.floor(time*30)
   local offset=if canShift then math.sin(frame*17+record.Phase)*(config.Amplitude or 1.4) else 0
   main.Position=UDim2.fromOffset(offset,if canShift then .35*math.cos(frame*11) else 0)
   main.Rotation=if canShift then 0 else .35*math.sin(frame*11)
   record.Left.Position=UDim2.fromOffset(if canShift then offset-1.4 else 0,0)
   record.Right.Position=UDim2.fromOffset(if canShift then offset+1.4 else 0,0)
  else main.Position=UDim2.fromOffset(0,0);main.Rotation=0 end
 end
end
function Effects.Unbind(label)
 local record=records[label];if not record then return end
 records[label]=nil
 for _,connection in record.Connections do connection:Disconnect() end
 for _,connection in record.StyleConnections do connection:Disconnect() end
 for _,layer in record.Layers do layer:Destroy() end
 if label.Parent then
  write(record,function()
   label.TextTransparency=record.TextAlpha;label.TextStrokeTransparency=record.StrokeAlpha
   label.ClipsDescendants=record.Clip
   for stroke,alpha in record.Strokes do if stroke.Parent then stroke.Transparency=alpha end end
  end)
 end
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
  TextAlpha=label.TextTransparency,StrokeAlpha=label.TextStrokeTransparency,Clip=label.ClipsDescendants,Phase=serial*.73,CheckAt=0}
 records[label]=record
 local function layer(name)
  local copy=Instance.new('TextLabel');copy.Name=name;copy.BackgroundTransparency=1
  copy.Size=UDim2.fromScale(1,1);copy.Position=UDim2.fromOffset(0,0);copy.BorderSizePixel=0
  copy.Active=false;copy.Selectable=false;copy.Visible=false;copy.Parent=label
  table.insert(record.Layers,copy);return copy
 end
 record.Main=layer('LobbyNametagText')
 if config.Type=='Glitch' then record.Left=layer('LobbyNametagCyan');record.Right=layer('LobbyNametagPink') end
 copyText(record);copyStyles(record);record.Main.Visible=true
 write(record,function() label.TextTransparency=1;label.TextStrokeTransparency=1;label.ClipsDescendants=false end)
 connect(record.Connections,label.Changed,function(property)
  if record.Writing then return end
  if property=='TextTransparency' then record.TextAlpha=label.TextTransparency
  elseif property=='TextStrokeTransparency' then record.StrokeAlpha=label.TextStrokeTransparency
  elseif property=='ClipsDescendants' then
   record.Clip=label.ClipsDescendants;write(record,function() label.ClipsDescendants=false end)
  end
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
