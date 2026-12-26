local Service = {}
Service.__index = Service

function Service.new(options)
	local self = setmetatable({Options=options, Busy={}, Policy={}, LastRequest={}, Products={}}, Service)
	for id, definition in options.Catalog do
		local seen = {}
		for _, reward in definition.Rewards do
			assert(not seen[reward.Skin], 'Duplicate crate skin: '..reward.Skin)
			seen[reward.Skin] = true
		end
		if (definition.ProductId or 0) > 0 then
			assert(not self.Products[definition.ProductId], 'Duplicate crate product')
			assert(not options.Products[definition.ProductId], 'Crate product conflicts with currency product')
			self.Products[definition.ProductId] = id
		end
	end
	return self
end

function Service:PaidAllowed(player, force)
	local now = self.Options.Now()
	local cached = self.Policy[player]
	if not force and cached and cached.Expires > now then return cached.Allowed end
	local ok, policy = pcall(self.Options.GetPolicy, player)
	local allowed = ok and type(policy) == 'table' and policy.ArePaidRandomItemsRestricted == false
	if not self.Options.IsPresent or self.Options.IsPresent(player) then
		self.Policy[player] = {Allowed=allowed, Expires=now+(if ok then 300 else 15)}
	end
	return allowed
end

local function remaining(data, definition)
	local owned, available = {}, {}
	for _, skin in data.OwnedSkins or {} do owned[skin] = true end
	for _, reward in definition.Rewards do
		if not owned[reward.Skin] then table.insert(available, reward) end
	end
	return available, owned
end

function Service:Snapshot(data, allowed)
	local crates = {}
	for id, definition in self.Options.Catalog do
		local stock = (data.CrateInventory or {})[id] or {}
		local earned, paid = stock.Earned or 0, stock.Paid or 0
		local available, owned = remaining(data, definition)
		local rewards = {}
		for _, reward in definition.Rewards do
			table.insert(rewards, {Tower=reward.Tower, Skin=reward.Skin, Owned=owned[reward.Skin]==true,
				Chance=if owned[reward.Skin] or #available==0 then 0 else 100/#available})
		end
		crates[id] = {Amount=earned+paid, Earned=earned, Paid=paid, Remaining=#available, Rewards=rewards,
			CanOpen=#available>0 and (earned>0 or (allowed and paid>0)),
			OnSale=definition.OnSale==true,
			CanPurchase=definition.OnSale==true and allowed and #available>0 and earned+paid==0 and (definition.ProductId or 0)>0}
	end
	return {Version=data.CrateVersion or 0, Crates=crates, PaidAllowed=allowed}
end

-- No yield or external side effect inside UpdateAsync's retryable callback.
-- The same profile key atomically holds stock, ownership and replay protection.
function Service:Commit(player, mutate)
	local options = self.Options
	local loaded = options.GetData(player)
	if not loaded then return {Ok=false, Message='Player data is still loading.'} end
	local result
	local ok, stored = pcall(function()
		return options.Store:UpdateAsync(player.UserId, function(old)
			local data = if type(old)=='table' then options.Profile.Copy(old) else options.Profile.MergeForSave(loaded,nil)
			options.Profile.UnionSkins(data, loaded.OwnedSkins)
			data.CrateInventory = data.CrateInventory or {}
			data.CrateOpenReceipts = data.CrateOpenReceipts or {}
			data.DeveloperProductReceipts = data.DeveloperProductReceipts or {}
			result = mutate(data)
			if not result.Ok then return nil end
			data.CrateVersion = (data.CrateVersion or 0)+1
			return data
		end)
	end)
	if not ok then
		warn('Crate purchase/open save failed:', stored)
		return {Ok=false, Retry=true, Message='Could not confirm the save. Please retry.'}
	end
	if not result or not result.Ok or type(stored)~='table' then
		return result or {Ok=false, Retry=true, Message='Could not confirm the save. Please retry.'}
	end
	if options.GetData(player)==loaded then options.Profile.Sync(loaded, stored) end
	return result
end

function Service:Handle(player, action, id, token)
	local options = self.Options
	local data = options.GetData(player)
	if not data then return {Ok=false, Message='Player data is still loading.'} end
	local allowed = self:PaidAllowed(player, action~='Snapshot')
	if action=='Snapshot' then return {Ok=true, Snapshot=self:Snapshot(data, allowed)} end
	local definition = type(id)=='string' and options.Catalog[id]
	if not definition then return {Ok=false, Message='Unknown crate.'} end
	if action=='Purchase' then
		local snapshot = self:Snapshot(data, allowed)
		if not allowed then
			return {Ok=false, Restricted=true, Message='Robux crate purchases are restricted for this player.', Snapshot=snapshot}
		end
		if not snapshot.Crates[id].CanPurchase then
			return {Ok=false, Message='This crate cannot currently be purchased.', Snapshot=snapshot}
		end
		return {Ok=true, ProductId=definition.ProductId, Snapshot=snapshot}
	end
	if action~='Open' or type(token)~='string' or #token<8 or #token>80 then
		return {Ok=false, Message='Invalid opening request.'}
	end
	local roll = options.Roll() -- One roll even if UpdateAsync retries its callback.
	local result = self:Commit(player, function(profile)
		for _, receipt in profile.CrateOpenReceipts do
			if receipt.Token==token then
				if receipt.Crate~=id then return {Ok=false, Message='Invalid opening receipt.'} end
				return {Ok=true, Reward=options.Profile.Copy(receipt.Reward), Duplicate=true}
			end
		end
		local available = remaining(profile, definition)
		if #available==0 then return {Ok=false, Message='You already own every skin in this crate.'} end
		local stock = profile.CrateInventory[id]
		if stock and (stock.Earned or 0)>0 then stock.Earned-=1
		elseif stock and allowed and (stock.Paid or 0)>0 then stock.Paid-=1
		else return {Ok=false, Message='You have no eligible crates to open.'} end
		local reward = available[math.clamp(math.floor(roll*#available)+1, 1, #available)]
		options.Profile.UnionSkins(profile, {reward.Skin})
		local granted = {Tower=reward.Tower, Skin=reward.Skin}
		table.insert(profile.CrateOpenReceipts, {Token=token, Crate=id, Reward=granted})
		while #profile.CrateOpenReceipts>64 do table.remove(profile.CrateOpenReceipts, 1) end
		return {Ok=true, Reward=granted}
	end)
	result.Snapshot = self:Snapshot(data, allowed)
	if result.Ok then self:Publish(player) end
	return result
end

function Service:Request(player, action, id, token)
	if action~='Snapshot' and action~='Purchase' and action~='Open' then return {Ok=false, Message='Invalid request.'} end
	local now = self.Options.Now()
	if self.Busy[player] or now-(self.LastRequest[player] or -math.huge)<0.25 then
		return {Ok=false, Retry=true, Message='Please wait before trying again.'}
	end
	self.LastRequest[player] = now
	self.Busy[player] = true
	local ok, result = pcall(self.Handle, self, player, action, id, token)
	self.Busy[player] = nil
	if not ok then warn('Crate request failed:', result);return {Ok=false, Retry=true, Message='Unable to complete the request. Please retry.'} end
	return result
end

function Service:Publish(player)
	if self.Options.GetData(player) and self.Options.Publish then
		local ok, message = pcall(self.Options.Publish, player, self)
		if not ok then warn('Crate UI update failed:', message) end
	end
end

function Service:Receipt(player, receipt)
	local id = self.Products[receipt.ProductId]
	local product = self.Options.Products[receipt.ProductId]
	if not id and not product then return false end
	if self.Busy[player] then return false end
	self.Busy[player] = true
	local ok, result = pcall(function()
		-- Recheck on the server even if a modified client prompted this product directly.
		local allowed = not id or self:PaidAllowed(player, true)
		return self:Commit(player, function(data)
			local key = tostring(receipt.PurchaseId)
			if data.DeveloperProductReceipts[key] then return {Ok=true, Duplicate=true} end
			if id and not allowed then return {Ok=false, Restricted=true, Message='Robux crate purchases are restricted for this player.'} end
			local grants = {}
			if id then
				local stock = data.CrateInventory[id] or {Earned=0, Paid=0}
				stock.Paid = (stock.Paid or 0)+1
				data.CrateInventory[id] = stock
			else
				local before = {Coins=data.Coins or 150, Gems=data.Gems or 0}
				data.Coins, data.Gems = before.Coins, before.Gems
				product.give(data)
				for field, amount in before do grants[field]=data[field]-amount end
			end
			data.DeveloperProductReceipts[key] = {ProductId=receipt.ProductId, Grants=grants}
			return {Ok=true}
		end)
	end)
	self.Busy[player] = nil
	if not ok or not result.Ok then return false end
	self:Publish(player)
	return true, result.Duplicate
end

function Service:GrantEarned(player, id, amount)
	if not self.Options.Catalog[id] or type(amount)~='number' or amount~=math.floor(amount) or amount<1 or amount>1000 then return false end
	if self.Busy[player] then return false end
	self.Busy[player] = true
	local ok, result = pcall(self.Commit, self, player, function(data)
		local stock = data.CrateInventory[id] or {Earned=0, Paid=0}
		stock.Earned = (stock.Earned or 0)+amount
		data.CrateInventory[id] = stock
		return {Ok=true}
	end)
	self.Busy[player] = nil
	if not ok or not result.Ok then return false end
	self:Publish(player)
	return true
end

function Service.Start(getData, store, products, grantParent)
	local Rep = game:GetService('ReplicatedStorage')
	local Players = game:GetService('Players')
	local PolicyService = game:GetService('PolicyService')
	local random = Random.new()
	local function create(parent, class, name)
		local object = parent:FindFirstChild(name)
		if object then assert(object:IsA(class), name..' has the wrong class');return object end
		object=Instance.new(class);object.Name=name;object.Parent=parent;return object
	end
	local remotes = create(Rep, 'Folder', 'CrateRemotes')
	local request = create(remotes, 'RemoteFunction', 'Request')
	local updated = create(remotes, 'RemoteEvent', 'Updated')
	local service = Service.new({Catalog=require(Rep.GameModules.CrateDefinitions), Profile=require(Rep.GameModules.CrateProfile),
		Store=store, GetData=getData, IsPresent=function(player) return player.Parent==Players end, Products=products, Now=os.clock, Roll=function() return random:NextNumber() end,
		GetPolicy=function(player) return PolicyService:GetPolicyInfoForPlayerAsync(player) end,
		Publish=function(player, current)
			if player.Parent~=Players then return end
			local data=getData(player)
			if data then Rep.Events.UpdateDataUI:FireClient(player,data) end
			Rep.Refresh:FireClient(player)
			task.spawn(function()
				local allowed=current:PaidAllowed(player)
				local data=getData(player)
				if player.Parent==Players and data then updated:FireClient(player, current:Snapshot(data, allowed)) end
			end)
		end})
	request.OnServerInvoke=function(player, ...) return service:Request(player, ...) end
	local grant = create(grantParent, 'BindableFunction', 'GrantEarnedCrate')
	grant.OnInvoke=function(player, id, amount)
		if typeof(player)~='Instance' or not player:IsA('Player') or player.Parent~=Players or type(id)~='string' then return false end
		return service:GrantEarned(player, id, amount)
	end
	Players.PlayerRemoving:Connect(function(player)
		service.Policy[player]=nil;service.LastRequest[player]=nil;service.Busy[player]=nil
	end)
	return service
end

return Service
