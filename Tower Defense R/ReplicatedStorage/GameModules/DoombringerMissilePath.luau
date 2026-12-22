-- Smooth skyward cubic with an endpoint-safe curl. Sample by traveled distance.
local Path={}
Path.__index=Path
function Path:Point(t)
 local u=1-t
 local angle=self.Phase+self.Turns*t
 local wave=self.Right*math.sin(angle)+self.Forward*math.cos(angle)
 return self.A*(u*u*u)+self.B*(3*u*u*t)+self.C*(3*u*t*t)+self.D*(t*t*t)
  +wave*(self.Curl*16*t*t*u*u*u)
end
function Path:Tangent(t)
 local u=1-t
 local angle=self.Phase+self.Turns*t
 local sine,cosine=math.sin(angle),math.cos(angle)
 local envelope=16*t*t*u*u*u
 local derivative=32*t*u*u*u-48*t*t*u*u
 local wave=self.Right*(derivative*sine+envelope*self.Turns*cosine)
  +self.Forward*(derivative*cosine-envelope*self.Turns*sine)
 return (self.B-self.A)*(3*u*u)+(self.C-self.B)*(6*u*t)+(self.D-self.C)*(3*t*t)+wave*self.Curl
end
function Path.new(data)
 local phase=data.Phase or 0
 local right=Vector3.new(math.cos(phase),0,math.sin(phase))
 local side=data.Side or right*8
 local height=math.max(1,data.Height or 65)
 local self=setmetatable({A=data.From,B=data.From+Vector3.yAxis*height+side*.15,
  C=data.To+Vector3.yAxis*(height*.9)+side,D=data.To,
  Right=right,Forward=right:Cross(Vector3.yAxis),Phase=phase,
  Turns=(data.Turns or 1.5)*math.pi*2,Curl=data.Curl or 8,
  Lengths={0},Length=0},Path)
 local previous=self:Point(0)
 for index=1,64 do
  local point=self:Point(index/64)
  self.Length+=(point-previous).Magnitude;self.Lengths[index+1]=self.Length;previous=point
 end
 return self
end
function Path:Sample(progress)
 progress=math.clamp(progress,0,1)
 local distance=progress*self.Length
 local low,high=1,65
 while low<high do
  local middle=math.floor((low+high)/2)
  if self.Lengths[middle]<distance then low=middle+1 else high=middle end
 end
 local upper=math.max(2,low)
 local before,after=self.Lengths[upper-1],self.Lengths[upper]
 local blend=after-before>1e-8 and (distance-before)/(after-before) or 0
 local t=progress>=1 and 1 or (upper-2+blend)/64
 local direction=self:Tangent(t)
 if direction.Magnitude<1e-6 then
  direction=self:Point(math.min(1,t+.001))-self:Point(math.max(0,t-.001))
 end
 if direction.Magnitude<1e-6 then direction=Vector3.yAxis end
 return self:Point(t),direction.Unit
end
return Path
