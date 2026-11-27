-- Enemy effects are tower-owned after application. Never schedule their expiry
-- through a boss TaskScope or Match.After callback cancelled by source death.
local RunService=game:GetService('RunService')
local Lifetime={}
local active={}
function Lifetime.Track(config,marker,deadline)
 if type(deadline)~='number' or deadline~=deadline or math.abs(deadline)==math.huge then deadline=os.clock() end
 active[marker]={Config=config,Deadline=deadline}
end
function Lifetime.Apply(config,duration)
 if not config or not config.Parent or type(duration)~='number' or duration~=duration
  or duration<=0 or duration==math.huge then return nil end
 local speed=workspace.Info.GameSpeed.Value
 if speed<=0 then speed=1 end
 local marker=Instance.new('NumberValue')
 marker.Name='Stunned';marker.Value=duration
 -- Register before parenting so even interrupted/deferred ChildAdded processing
 -- cannot leave a marker without independent expiry ownership.
 Lifetime.Track(config,marker,os.clock()+duration/speed)
 marker.Parent=config
 return marker
end
RunService.Heartbeat:Connect(function()
 local now=os.clock()
 for marker,record in active do
  local config=record.Config
  if marker.Parent~=config or not config.Parent then
   active[marker]=nil
  elseif now>=record.Deadline then
   active[marker]=nil
   pcall(marker.Destroy,marker)
   if config.Parent and not config:FindFirstChild('Stunned') then config:SetAttribute('StunnedUntil',nil) end
  end
 end
end)
return Lifetime
