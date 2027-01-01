-- Ordered ability groups, independent of UI and input. Only local-owned towers enter groups.
local Abilities=require(script.Parent.TowerAbilities)
local Roster={};Roster.__index=Roster
function Roster.new(owner)
 return setmetatable({Owner=owner,Groups={},Order={},Models={},Pending={},Serial=0},Roster)
end
function Roster:Remove(model)
 local record=self.Models[model]
 if not record then return end
 self.Models[model]=nil;self.Pending[model]=nil
 for name in record.Types do
  local group=self.Groups[name]
  if group then
   group[model]=nil
   if not next(group) then
    self.Groups[name]=nil
    table.remove(self.Order,table.find(self.Order,name))
   end
  end
 end
end
function Roster:Update(model)
 local config=model:FindFirstChild('Config')
 local owner=config and config:FindFirstChild('Owner')
 local health=config and config:FindFirstChild('Health')
 local hp=health and health:FindFirstChild('HealthValue')
 if not model.Parent or not owner or owner.Value~=self.Owner or hp and hp.Value<=0 then self:Remove(model);return end
 local record=self.Models[model]
 if not record then
  self.Serial+=1;record={Types={},Serial=self.Serial};self.Models[model]=record
 end
 for _,name in Abilities.Names do
  local has=Abilities.Has(config,name)
  if has and not record.Types[name] then
   record.Types[name]=true
   if not self.Groups[name] then self.Groups[name]={};table.insert(self.Order,name) end
   self.Groups[name][model]=record
  elseif not has and record.Types[name] then
   record.Types[name]=nil
   local group=self.Groups[name];group[model]=nil
   if not next(group) then self.Groups[name]=nil;table.remove(self.Order,table.find(self.Order,name)) end
  end
 end
end
function Roster:Key(name)
 local index=table.find(self.Order,name)
 return index and Abilities.Keys[index] or ''
end
function Roster:Reserve(model,seconds)
 self.Pending[model]={Until=os.clock()+1,Seconds=math.max(0,seconds or 0)}
end
function Roster:PendingNow(model)
 local pending=self.Pending[model]
 if pending and (os.clock()>=pending.Until or Abilities.Remaining(model)>0) then self.Pending[model]=nil;return nil end
 return pending
end
function Roster:Cooldown(model)
 local pending=self:PendingNow(model)
 return if pending then pending.Seconds else Abilities.Remaining(model)
end
function Roster:State(name)
 local count,ready,remaining=0,0,math.huge
 for model in self.Groups[name] or {} do
  count+=1
  if not self:PendingNow(model) and Abilities.Ready(model,name) then ready+=1 end
  local cd=self:Cooldown(model)
  if cd>0 then remaining=math.min(remaining,cd) end
 end
 return count,ready,if remaining<math.huge then remaining else 0
end
function Roster:Nearest(name,position)
 if not position then return nil end
 local best,distance,serial=nil,math.huge,math.huge
 for model,record in self.Groups[name] or {} do
  local root=model.PrimaryPart or model:FindFirstChild('HumanoidRootPart')
  if root and not self:PendingNow(model) and Abilities.Ready(model,name) then
   local offset=root.Position-position
   local square=offset:Dot(offset)
   if square<distance or square==distance and record.Serial<serial then best=model;distance=square;serial=record.Serial end
  end
 end
 return best
end
return Roster
