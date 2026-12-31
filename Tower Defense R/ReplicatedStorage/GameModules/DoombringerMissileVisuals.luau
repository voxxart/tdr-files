local Path=require(script.Parent.DoombringerMissilePath)
local Visuals={}
Visuals.__index=Visuals
local function remove(list,index)
 list[index]=list[#list];list[#list]=nil
end
local function muzzle(enemy)
 local missiles=enemy and enemy:FindFirstChild('Missiles')
 local cannon=missiles and missiles:FindFirstChild('Cannon')
 local start=cannon and cannon:FindFirstChild('Start')
 if start and start:IsA('Attachment') then return start.WorldCFrame end
 if start and start:IsA('BasePart') then return start.CFrame end
end
function Visuals.new(world,parent,rep)
 return setmetatable({World=world,Parent=parent,Rep=rep,Flights={},Retired={},Bursts={},Parts={},Frames={},Maximum=64},Visuals)
end
function Visuals:HasWork() return #self.Flights+#self.Retired+#self.Bursts>0 end
function Visuals:Launch(enemy,data)
 if #self.Flights+#self.Retired>=self.Maximum then return false end
 local folder=self.Rep:FindFirstChild('Particles')
 local legacy=self.Rep:FindFirstChild('Particle')
 local template=(folder and folder:FindFirstChild('Rocket')) or (legacy and legacy:FindFirstChild('Rocket'))
 if not template or not (template:IsA('BasePart') or template:IsA('Model')) then return false end
 local object=template:Clone()
 if not object then return false end
 local pivot=object:GetPivot();local parts={};local emitters={};local trail
 local function prepare(part)
  part.Anchored=true;part.CanCollide=false;part.CanQuery=false;part.CanTouch=false
  table.insert(parts,{Part=part,Offset=pivot:ToObjectSpace(part.CFrame)})
 end
 if object:IsA('BasePart') then prepare(object) end
 for _,child in object:GetDescendants() do
  if child:IsA('Script') or child:IsA('LocalScript') then child:Destroy()
  elseif child:IsA('BasePart') then prepare(child)
  elseif child:IsA('Trail') or child:IsA('ParticleEmitter') then
   child.Enabled=true;table.insert(emitters,child)
   if child:IsA('Trail') then trail=child end
  end
 end
 if #parts==0 then object:Destroy();return false end
 if not trail then
  local root=parts[1].Part
  local a=Instance.new('Attachment');a.Position=Vector3.new(-.12,0,root.Size.Z*.5);a.Parent=root
  local b=Instance.new('Attachment');b.Position=Vector3.new(.12,0,root.Size.Z*.5);b.Parent=root
  trail=Instance.new('Trail');trail.Attachment0=a;trail.Attachment1=b;trail.Lifetime=.65
  trail.Color=ColorSequence.new(Color3.fromRGB(255,210,90),Color3.fromRGB(255,35,20))
  trail.Transparency=NumberSequence.new(.15,1);trail.WidthScale=NumberSequence.new(1,0)
  trail.LightEmission=1;trail.FaceCamera=true;trail.Parent=root;table.insert(emitters,trail)
 end
 local launch=table.clone(data)
 local frame=muzzle(enemy)
 if frame then launch.From=frame.Position end -- Match the interpolated client cannon exactly.
 local offset=template:GetAttribute('FrontOffset')
 if typeof(offset)~='CFrame' then offset=CFrame.new() end
 local flight={Source=enemy,Id=data.Id,Object=object,Parts=parts,Emitters=emitters,
  Path=Path.new(launch),Time=0,Duration=math.max(.05,data.Duration),Offset=offset,
  Right=frame and frame.RightVector or Vector3.xAxis}
 local position,direction=flight.Path:Sample(0)
 local right=flight.Right-direction*flight.Right:Dot(direction)
 if right.Magnitude<1e-5 then right=direction:Cross(math.abs(direction.Z)<.9 and Vector3.zAxis or Vector3.xAxis) end
 flight.Right=right.Unit
 object:PivotTo(CFrame.lookAt(position,position+direction,flight.Right:Cross(direction))*offset)
 object.Parent=self.Parent
 table.insert(self.Flights,flight)
 return true
end
function Visuals:Retire(index)
 local flight=self.Flights[index]
 for _,effect in flight.Emitters do if effect.Parent then effect.Enabled=false end end
 for _,entry in flight.Parts do if entry.Part.Parent then entry.Part.Transparency=1 end end
 table.insert(self.Retired,{Source=flight.Source,Object=flight.Object,Time=.7})
 remove(self.Flights,index)
end
function Visuals:Impact(enemy,id,position,radius)
 for index=#self.Flights,1,-1 do
  local flight=self.Flights[index]
  if flight.Source==enemy and flight.Id==id then self:Retire(index);break end
 end
 if #self.Bursts>=32 then return end
 local folder=self.Rep:FindFirstChild('Particles')
 local legacy=self.Rep:FindFirstChild('Particle')
 local template=(folder and folder:FindFirstChild('DemoExplosion')) or (legacy and legacy:FindFirstChild('DemoExplosion'))
 if not template or not (template:IsA('Model') or template:IsA('BasePart')) then return end
 local object=template:Clone()
 if not object then return end
 local parts,emitters,lights={},{},{}
 local lifetime=4.35
 local function prepare(part)
  part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
  table.insert(parts,part)
 end
 if object:IsA('BasePart') then prepare(object) end
 for _,child in object:GetDescendants() do
  if child:IsA('Script') or child:IsA('LocalScript') then child:Destroy()
  elseif child:IsA('BasePart') then prepare(child)
  elseif child:IsA('ParticleEmitter') then
   child.Enabled=false -- This is a one-shot burst, never a continuous emitter.
   table.insert(emitters,child)
   local rate=child.TimeScale or 1
   if rate<=0 then rate=1 end
   lifetime=math.max(lifetime,child.Lifetime.Max/rate+.25)
  elseif child:IsA('PointLight') or child:IsA('SpotLight') or child:IsA('SurfaceLight') then
   table.insert(lights,{Object=child,Brightness=child.Brightness})
  end
 end
 if #parts==0 then object:Destroy();return end
 local inner=object:FindFirstChild('Inner',true)
 if not inner or not inner:IsA('BasePart') then inner=parts[1] end
 local outer=object:FindFirstChild('Outer',true)
 if outer and not outer:IsA('BasePart') then outer=nil end
 -- Place Inner exactly at the hit, preserving the model's authored relative layout.
 object:PivotTo(object:GetPivot()+(position-inner.CFrame.Position));object.Parent=self.Parent
 inner.Transparency=0
 for _,emitter in emitters do if emitter.Parent then emitter:Emit(15) end end
 local sound=inner:FindFirstChild('Explosion',true)
 if sound and sound:IsA('Sound') then
  sound.Looped=false;sound.TimePosition=0;sound:Play()
  lifetime=math.max(lifetime,sound.TimeLength/math.max(.01,sound.PlaybackSpeed)+.25)
 else sound=nil end
 local started=os.clock()
 table.insert(self.Bursts,{Source=enemy,Object=object,Parts=parts,Lights=lights,Time=0,Radius=radius,
  Inner=inner,InnerSize=inner.Size,Outer=outer,OuterSize=outer and outer.Size,
  Sound=sound,SoundLoaded=sound and sound.TimeLength>0,ExpiresAt=started+lifetime})
end
function Visuals:Step(dt)
 table.clear(self.Parts);table.clear(self.Frames)
 for index=#self.Flights,1,-1 do
  local flight=self.Flights[index]
  if not flight.Source.Parent or not flight.Object.Parent then
   flight.Object:Destroy();remove(self.Flights,index)
  else
   flight.Time+=if flight.Source:GetAttribute('Frozen') then 0 else math.max(0,dt)
   local progress=math.min(1,flight.Time/flight.Duration)
   local position,direction=flight.Path:Sample(progress)
   -- Transport the previous right axis along the tangent; no vertical-up singularity.
   local right=flight.Right-direction*flight.Right:Dot(direction)
   if right.Magnitude<1e-5 then
    right=direction:Cross(math.abs(direction.Z)<.9 and Vector3.zAxis or Vector3.xAxis)
   end
   flight.Right=right.Unit
   local frame=CFrame.lookAt(position,position+direction,flight.Right:Cross(direction))*flight.Offset
   for _,entry in flight.Parts do
    if entry.Part.Parent then table.insert(self.Parts,entry.Part);table.insert(self.Frames,frame*entry.Offset) end
   end
   -- Impact is authoritative. Bound visuals if its packet is delayed/missing.
   if flight.Time>flight.Duration+.5 then self:Retire(index) end
  end
 end
 if #self.Parts>0 then self.World:BulkMoveTo(self.Parts,self.Frames,Enum.BulkMoveMode.FireCFrameChanged) end
 table.clear(self.Parts);table.clear(self.Frames)
 for index=#self.Retired,1,-1 do
  local retired=self.Retired[index];retired.Time-=dt
  if retired.Time<=0 or not retired.Source.Parent then retired.Object:Destroy();remove(self.Retired,index) end
 end
 local wall=os.clock()
 for index=#self.Bursts,1,-1 do
  local burst=self.Bursts[index];burst.Time+=dt
  local sound=burst.Sound
  if sound and sound.Parent and not burst.SoundLoaded and sound.TimeLength>0 then
   burst.SoundLoaded=true
   burst.ExpiresAt=math.max(burst.ExpiresAt,wall+sound.TimeLength/math.max(.01,sound.PlaybackSpeed)+.25)
  end
  if wall>=burst.ExpiresAt or not burst.Source.Parent or not burst.Object.Parent then
   burst.Object:Destroy();remove(self.Bursts,index)
  elseif not burst.Hidden then
   if burst.Time>=.65 then
    for _,part in burst.Parts do if part.Parent then part.Transparency=1 end end
    for _,light in burst.Lights do if light.Object.Parent then light.Object.Brightness=0 end end
    burst.Hidden=true
   else
    local phase=math.clamp(burst.Time/.3,0,2)
    local pulse=phase<=1 and 1-(1-phase)^3 or 1-(phase-1)^3
    if burst.Inner.Parent then
     burst.Inner.Size=burst.InnerSize+(Vector3.one*burst.Radius-burst.InnerSize)*pulse
    end
    if burst.Outer and burst.Outer.Parent then
     burst.Outer.Size=burst.OuterSize+(Vector3.one*(burst.Radius*2)-burst.OuterSize)*pulse
    end
    for _,light in burst.Lights do
     if light.Object.Parent then light.Object.Brightness=light.Brightness*(1-burst.Time/.65) end
    end
   end
  end
 end
end
function Visuals:Clear(enemy)
 for _,list in {self.Flights,self.Retired,self.Bursts} do
  for index=#list,1,-1 do
   if not enemy or list[index].Source==enemy then list[index].Object:Destroy();remove(list,index) end
  end
 end
 table.clear(self.Parts);table.clear(self.Frames)
end
return Visuals
