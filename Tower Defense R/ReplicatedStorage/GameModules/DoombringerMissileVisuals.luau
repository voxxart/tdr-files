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
 local orb=Instance.new('Part');orb.Name='DoombringerMissileImpact';orb.Shape=Enum.PartType.Ball
 orb.Anchored=true;orb.CanCollide=false;orb.CanTouch=false;orb.CanQuery=false
 orb.Material=Enum.Material.Neon;orb.Color=Color3.fromRGB(255,100,35)
 orb.Size=Vector3.one;orb.CFrame=CFrame.new(position);orb.Parent=self.Parent
 local light=Instance.new('PointLight');light.Color=orb.Color;light.Range=radius*3;light.Brightness=3;light.Parent=orb
 table.insert(self.Bursts,{Source=enemy,Object=orb,Light=light,Time=0,Radius=radius})
end
function Visuals:Step(dt)
 table.clear(self.Parts);table.clear(self.Frames)
 for index=#self.Flights,1,-1 do
  local flight=self.Flights[index]
  if not flight.Source.Parent or not flight.Object.Parent then
   flight.Object:Destroy();remove(self.Flights,index)
  else
   flight.Time+=math.max(0,dt)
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
 for index=#self.Bursts,1,-1 do
  local burst=self.Bursts[index];burst.Time+=dt
  if burst.Time>=.35 or not burst.Source.Parent or not burst.Object.Parent then burst.Object:Destroy();remove(self.Bursts,index)
  else
   local p=burst.Time/.35;local eased=1-(1-p)^3
   burst.Object.Size=Vector3.one*(1+burst.Radius*2*eased)
   burst.Object.Transparency=.15+.85*p;burst.Light.Brightness=3*(1-p)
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
