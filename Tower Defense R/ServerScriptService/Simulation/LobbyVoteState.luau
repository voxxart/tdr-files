-- Authoritative pre-match map/modifier ballot and real-time ready countdown.
local State={}
State.__index=State
function State.new(maps,modifiers,players,now)
 local self=setmetatable({Maps=maps,Modifiers=modifiers,Members={},Ready={},Order={},NextOrder=0,Deadline=now+60,Active=true},State)
 for _,player in players do self.Members[player.UserId]=true end
 return self
end
function State:IsOpen(now) return self.Active and now<self.Deadline end
function State:Counts()
 local ready,total=0,0
 for id in self.Members do total+=1;if self.Ready[id] then ready+=1 end end
 return ready,total
end
function State:AllReady(now)
 local ready,total=self:Counts()
 if total>0 and ready==total then self.Deadline=math.min(self.Deadline,now+(if total==1 then 5 else 4)) end
end
function State:Join(id,now)
 if not self:IsOpen(now) or self.Members[id] then return false end
 self.Members[id]=true
 return true
end
function State:Leave(id,now)
 self.Members[id]=nil;self.Ready[id]=nil
 for _,ballot in {self.Maps,self.Modifiers} do
  for _,ids in ballot do local index=table.find(ids,id);if index then table.remove(ids,index) end end
 end
 if self:IsOpen(now) then self:AllReady(now) end
end
function State:Vote(id,page,choice,now)
 if not self:IsOpen(now) or not self.Members[id] or type(choice)~='string' then return false end
 local ballot=if page=='Map' then self.Maps elseif page=='Modifier' then self.Modifiers else nil
 if not ballot or not ballot[choice] or table.find(ballot[choice],id) then return false end
 for _,ids in ballot do local index=table.find(ids,id);if index then table.remove(ids,index) end end
 if not self.Order[id] then self.NextOrder+=1;self.Order[id]=self.NextOrder end
 table.insert(ballot[choice],id)
 return true
end
function State:ReadyUp(id,now)
 if not self:IsOpen(now) or not self.Members[id] or self.Ready[id] then return false end
 self.Ready[id]=true
 local ready,total=self:Counts()
 if ready==total then self:AllReady(now)
 elseif self.Deadline-now>=8 then self.Deadline-=8 end
 return true
end
function State:Snapshot(now)
 local ready,total=self:Counts()
 local readiness,order={},{}
 for id,value in self.Ready do readiness[tostring(id)]=value end
 for id,value in self.Order do order[tostring(id)]=value end
 return {Active=self:IsOpen(now),Remaining=math.max(0,math.ceil(self.Deadline-now)),Maps=self.Maps,Modifiers=self.Modifiers,
  Ready=readiness,Order=order,ReadyCount=ready,PlayerCount=total}
end
return State
