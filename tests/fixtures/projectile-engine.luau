-- Geometry boundary for deterministic projectile integration tests.
return function(engine)
 local vec,frame
 local vm={}
 vm.__index=function(v,key)
  if key=='Magnitude' then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
  if key=='Unit' then local m=v.Magnitude;return vec(v.X/m,v.Y/m,v.Z/m) end
  if key=='Dot' then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
  if key=='Cross' then return function(a,b) return vec(a.Y*b.Z-a.Z*b.Y,a.Z*b.X-a.X*b.Z,a.X*b.Y-a.Y*b.X) end end
 end
 vm.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
 vm.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
 vm.__mul=function(a,b) if type(a)=='number' then a,b=b,a end;return vec(a.X*b,a.Y*b,a.Z*b) end
 vm.__div=function(a,b) return vec(a.X/b,a.Y/b,a.Z/b) end
 vm.__unm=function(a) return vec(-a.X,-a.Y,-a.Z) end
 vec=function(x,y,z) return setmetatable({X=x,Y=y,Z=z,Kind='Vector3'},vm) end
 local Vector3={new=vec,zero=vec(0,0,0),one=vec(1,1,1),xAxis=vec(1,0,0),yAxis=vec(0,1,0),zAxis=vec(0,0,1)}
 local function rotate(f,v) return f.RightVector*v.X+f.UpVector*v.Y-f.LookVector*v.Z end
 local fm={}
 fm.__index=function(f,key)
  if key=='Rotation' then return frame(Vector3.zero,f.RightVector,f.UpVector,f.LookVector) end
  if key=='Inverse' then return function(self)
   local r=vec(self.RightVector.X,self.UpVector.X,-self.LookVector.X)
   local u=vec(self.RightVector.Y,self.UpVector.Y,-self.LookVector.Y)
   local look=vec(-self.RightVector.Z,-self.UpVector.Z,self.LookVector.Z)
   local result=frame(Vector3.zero,r,u,look);result.Position=-rotate(result,self.Position);return result
  end end
  if key=='ToObjectSpace' then return function(a,b) return a:Inverse()*b end end
 end
 fm.__mul=function(a,b) return frame(a.Position+rotate(a,b.Position),rotate(a,b.RightVector),rotate(a,b.UpVector),rotate(a,b.LookVector)) end
 fm.__add=function(a,b) return frame(a.Position+b,a.RightVector,a.UpVector,a.LookVector) end
 frame=function(p,r,u,look) return setmetatable({Position=p,RightVector=r or Vector3.xAxis,UpVector=u or Vector3.yAxis,LookVector=look or -Vector3.zAxis,Kind='CFrame'},fm) end
 local CFrame={}
 function CFrame.new(a,b,c) return frame(type(a)=='table' and a or vec(a or 0,b or 0,c or 0)) end
 function CFrame.lookAt(p,to,up)
  local forward=(to-p).Unit;local right=forward:Cross(up or Vector3.yAxis)
  assert(right.Magnitude>1e-7,'singular projectile orientation')
  right=right.Unit
  return frame(p,right,right:Cross(forward).Unit,forward)
 end
 function CFrame.Angles(x,y,z)
  local rx=frame(Vector3.zero,Vector3.xAxis,vec(0,math.cos(x),math.sin(x)),vec(0,math.sin(x),-math.cos(x)))
  local ry=frame(Vector3.zero,vec(math.cos(y),0,-math.sin(y)),Vector3.yAxis,vec(-math.sin(y),0,-math.cos(y)))
  local rz=frame(Vector3.zero,vec(math.cos(z),math.sin(z),0),vec(-math.sin(z),math.cos(z),0),-Vector3.zAxis)
  return rx*ry*rz
 end
 local node
 node=function(class,name,parent)
  local n=engine.Node(class,name)
  local basic=n.IsA
  rawset(n,'IsA',function(self,kind) return kind=='BasePart' and (class=='Part' or class=='MeshPart' or class=='BasePart') or basic(self,kind) end)
  if n:IsA('BasePart') then n.CFrame=CFrame.new();n.Position=Vector3.zero;n.Size=vec(1,1,2);n.Transparency=0 end
  rawset(n,'GetPivot',function(self)
   if self:IsA('BasePart') then return self.CFrame end
   return self.PrimaryPart and self.PrimaryPart.CFrame or self.Pivot or CFrame.new()
  end)
  rawset(n,'PivotTo',function(self,to)
   if self:IsA('BasePart') then self.CFrame=to;self.Position=to.Position
   else
    local from=self:GetPivot()
    for _,p in self:GetDescendants() do if p:IsA('BasePart') then p.CFrame=to*from:ToObjectSpace(p.CFrame);p.Position=p.CFrame.Position end end
    self.Pivot=to
   end
  end)
  rawset(n,'Clone',function(self)
   local copy=node(self.Class,self.Name)
   for key,v in self.Props do if key~='Parent' then copy[key]=v end end
   copy.Attributes=table.clone(self.Attributes)
   for _,child in self:GetChildren() do child:Clone().Parent=copy end
   if self.PrimaryPart then copy.PrimaryPart=copy:FindFirstChild(self.PrimaryPart.Name,true) end
   return copy
  end)
  if parent then n.Parent=parent end
  return n
 end
 local function typeofValue(v)
  if type(v)=='table' then if v.Kind then return v.Kind elseif v.Class then return 'Instance' end end
  return typeof(v)
 end
 local Color3={fromRGB=function(r,g,b) return {R=r/255,G=g/255,B=b/255} end}
 local function sequence(a,b) return {a,b} end
 return {Vector3=Vector3,CFrame=CFrame,Node=node,Instance={new=function(class) return node(class) end},typeof=typeofValue,
  Color3=Color3,ColorSequence={new=sequence},NumberSequence={new=sequence},
  Enum={BulkMoveMode={FireCFrameChanged=1},PartType={Ball=1},Material={Neon=1}}}
end
