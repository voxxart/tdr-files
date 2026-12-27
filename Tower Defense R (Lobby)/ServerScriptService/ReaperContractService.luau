local Service={}
Service.__index=Service
local active

function Service.new(options)
	return setmetatable({Options=options,Busy={},Pending={},Badges={},LastClaim={}},Service)
end

function Service:Publish(player)
	if self.Options.Publish then
		local ok,message=pcall(self.Options.Publish,player)
		if not ok then warn('Reaper contract UI update failed:',message) end
	end
end

function Service:Save(player)
	local ok,saved=pcall(self.Options.SaveData,player)
	if not ok or saved~=true then return false end
	local pending=self.Pending[player]
	self.Pending[player]=nil
	if pending=='Claim' and self.Options.Notify then
		local success,message=pcall(self.Options.Notify,player)
		if not success then warn('Reaper contract notification failed:',message) end
	end
	return true
end

function Service:Run(player,callback)
	if self.Busy[player] then return false end
	local data=self.Options.GetData(player)
	if not data then return false end
	self.Busy[player]=true
	local ok,result=pcall(function()
		if self.Pending[player] and not self:Save(player) then return false end
		return callback(data)
	end)
	self.Busy[player]=nil
	if not ok then warn('Reaper contract request failed:',result);return false end
	return result==true
end

function Service:Purchase(player)
	return self:Run(player,function(data)
		local definition=self.Options.Definition
		if definition.Unlocked(data) then self:Publish(player);return true end
		local balance=data[definition.Currency]
		if type(balance)~='number' or balance~=balance or balance==math.huge or balance<definition.Price then return false end
		-- No yielding between validation, debit, unlock and pending-save marker.
		data[definition.Currency]=balance-definition.Price
		data.UnlockedQuests=data.UnlockedQuests or {}
		table.insert(data.UnlockedQuests,definition.Unlock)
		self.Pending[player]='Purchase'
		local saved=self:Save(player)
		self:Publish(player)
		return saved
	end)
end

function Service:HasLegacyBadge(player)
	local cache=self.Badges[player]
	local now=self.Options.Now()
	if cache and cache.Expires>now then return cache.Owned end
	local owned=false
	for _,id in self.Options.Definition.LegacyBadges do
		local ok,result=pcall(self.Options.HasBadge,player,id)
		if ok and result==true then owned=true;break end
	end
	if self.Options.GetData(player) then self.Badges[player]={Owned=owned,Expires=now+60} end
	return owned
end

function Service:Claim(player)
	local now=self.Options.Now()
	if now-(self.LastClaim[player] or -math.huge)<0.5 then return false end
	self.LastClaim[player]=now
	return self:Run(player,function(data)
		local definition=self.Options.Definition
		if definition.Owned(data) then self:Publish(player);return true end
		local contract=definition.Unlocked(data) and definition.Complete(data)
		if not contract and not self:HasLegacyBadge(player) then return false end
		-- Badge lookup may yield; ownership is checked again before the grant.
		if self.Options.GetData(player)~=data then return false end
		if definition.Owned(data) then return true end
		data.OwnedTowers=data.OwnedTowers or {}
		table.insert(data.OwnedTowers,definition.Reward)
		self.Pending[player]='Claim'
		local saved=self:Save(player)
		self:Publish(player)
		return saved
	end)
end

function Service:Forget(player)
	self.Busy[player]=nil;self.Pending[player]=nil;self.Badges[player]=nil;self.LastClaim[player]=nil
end

function Service.Bind(options)
	active=Service.new(options)
	return active
end

function Service.PurchaseBound(player) return active and active:Purchase(player) or false end
function Service.ClaimBound(player) return active and active:Claim(player) or false end

return Service
