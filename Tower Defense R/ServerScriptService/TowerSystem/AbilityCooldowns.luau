-- One authoritative reservation per tower. No global cooldown between towers.
local Cooldowns={};Cooldowns.__index=Cooldowns
function Cooldowns.new(options)
 return setmetatable({Options=options,Active={}},Cooldowns)
end
function Cooldowns:Begin(model,name)
 local o=self.Options
 local config=model:FindFirstChild('Config')
 if self.Active[model] or not o.Abilities.Ready(model,name) then return nil end
 local cd=config:FindFirstChild('BuffCooldown')
 local duration=config:FindFirstChild('BuffLegnth')
 if not cd or type(cd.Value)~='number' or cd.Value~=cd.Value or cd.Value==math.huge or cd.Value<0 then return nil end
 local generation=o.Match.Capture()
 if not o.Match.IsCurrent(generation) then return nil end
 local seconds=math.max(duration and duration.Value or 0,cd.Value*math.max(0,o.Multiplier()))
 if seconds~=seconds or seconds==math.huge then return nil end
 local record={Generation=generation,Deadline=o.Match.Now()+seconds,Remaining=seconds}
 self.Active[model]=record -- Reserve synchronously before any ability callback can yield.
 model:SetAttribute('AbilityCooldownRemaining',seconds)
 return record,seconds
end
function Cooldowns:Cancel(model,record)
 if record and self.Active[model]~=record then return end
 self.Active[model]=nil
 model:SetAttribute('AbilityCooldownRemaining',0)
end
function Cooldowns:Step()
 local o=self.Options
 for model,record in self.Active do
  if not model.Parent or not o.Match.IsCurrent(record.Generation) then self:Cancel(model,record)
  else
   local remaining=math.max(0,record.Deadline-o.Match.Now())
   if remaining==0 then self:Cancel(model,record)
   else
    remaining=math.ceil(remaining*10)/10
    if remaining~=record.Remaining then record.Remaining=remaining;model:SetAttribute('AbilityCooldownRemaining',remaining) end
   end
  end
 end
end
return Cooldowns
