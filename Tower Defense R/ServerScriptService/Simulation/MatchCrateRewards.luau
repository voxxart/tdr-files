-- Independent server-only victory rolls. Existing earned-crate receipts own persistence.
local Service = {}
Service.__index = Service
local live
local odds = table.freeze({Easy=0.01,Normal=0.03,Hard=0.05})

function Service.new(options)
	return setmetatable({Options=options,Current={},Pending={},Connections={}},Service)
end

function Service:Begin(matchId)
	if self.MatchId==matchId then return false end
	self.MatchId=matchId;self.Terminal=false;table.clear(self.Current)
	return true
end

function Service:Complete(matchId,won,mode,players)
	if self.MatchId~=matchId then self:Begin(matchId) end
	if self.Terminal then return false end
	self.Terminal=true
	local chance=won==true and (odds[mode] or 0) or 0
	local pool={}
	if chance>0 then
		for id,definition in self.Options.Catalog do
			if type(id)=='string' and type(definition)=='table' and definition.OnSale==true
				and type(definition.Rewards)=='table' and #definition.Rewards>0 then table.insert(pool,id) end
		end
		table.sort(pool)
	end
	for _,player in players do
		if not self.Current[player.UserId] then
			local crates,grants={},{}
			for _,id in pool do
				local roll=self.Options.Roll()
				if type(roll)=='number' and roll>=0 and roll<chance then
					table.insert(crates,id);table.insert(grants,{Id=id,Amount=1})
				end
			end
			local data=self.Options.GetData(player)
			local record={Player=player,MatchId=matchId,Key='Match:'..matchId,Crates=crates,
				Snapshot=#crates>0 and data and self.Options.Profile.Copy(data) or nil,Saved=#crates==0,
				Receipt={Kind='Match',Id=matchId,Crates=grants,Grants={},Skins={},Towers={}}}
			self.Current[player.UserId]=record
			if record.Saved then self.Options.Publish(player,matchId,{})
			else self.Pending[record]=true end
		end
	end
	return true
end

function Service:Commit(record)
	if record.Saved then return true end
	if record.Busy then return false end
	local options=self.Options
	local loaded=options.GetData(record.Player)
	if not record.Snapshot and loaded then record.Snapshot=options.Profile.Copy(loaded) end
	if not record.Snapshot then return false end
	record.Busy=true
	local ok,stored=pcall(function()
		return options.Store:UpdateAsync(record.Player.UserId,function(old)
			local canonical=type(old)=='table' and old or options.Profile.MergeForSave(record.Snapshot,nil)
			if (canonical.QuestCrateReceipts or {})[record.Key] then return canonical end
			-- Mutate only the latest stored profile, preserving concurrent balances/purchases.
			local nextData=options.Profile.Copy(canonical)
			nextData.QuestCrateReceipts=nextData.QuestCrateReceipts or {}
			nextData.QuestCrateReceipts[record.Key]=options.Profile.Copy(record.Receipt)
			return options.Profile.MergeForSave(nextData,canonical)
		end)
	end)
	record.Busy=false
	local receipt=ok and type(stored)=='table' and (stored.QuestCrateReceipts or {})[record.Key]
	if not receipt then return false end
	record.Crates={}
	for _,grant in receipt.Crates or {} do table.insert(record.Crates,grant.Id) end
	record.Saved=true;self.Pending[record]=nil
	loaded=options.GetData(record.Player)
	if loaded then options.Profile.Sync(loaded,stored) end
	if self.MatchId==record.MatchId and self.Current[record.Player.UserId]==record then
		options.Publish(record.Player,record.MatchId,record.Crates)
	end
	record.Snapshot=nil
	return true
end

function Service:Retry(record)
	if record.Saved or record.Worker then return end
	record.Worker=true
	self.Options.Spawn(function()
		for attempt=1,3 do
			if self:Commit(record) then break end
			if attempt<3 then self.Options.Wait(attempt) end
		end
		record.Worker=false
		if not record.Saved and record.Snapshot then
			self.Options.Warn('Match crate save pending for user '..record.Player.UserId)
		end
	end)
end

function Service:Loaded(player)
	local record=self.Current[player.UserId]
	if record and record.Player==player and not record.Saved then self:Retry(record) end
end

function Service:Removing(player)
	for record in self.Pending do
		if record.Player==player then
			local loaded=self.Options.GetData(player)
			if not record.Snapshot and loaded then record.Snapshot=self.Options.Profile.Copy(loaded) end
			self:Retry(record)
		end
	end
end

function Service:Flush(deadline)
	for record in self.Pending do self:Retry(record) end
	while next(self.Pending) and self.Options.Now()<deadline do self.Options.Wait(0.1) end
	return next(self.Pending)==nil
end

function Service.Start(getData,store)
	if live then return live end
	local Rep=game:GetService('ReplicatedStorage')
	local Players=game:GetService('Players')
	local Http=game:GetService('HttpService')
	local Match=require(game.ServerScriptService.Simulation.MatchService)
	local modules=Rep:WaitForChild('GameModules')
	local info=workspace:WaitForChild('Info')
	local prefix=Http:GenerateGUID(false)
	local random=Random.new()
	local service=Service.new({Catalog=require(modules.CrateDefinitions),Profile=require(modules.CrateProfile),
		Store=store,GetData=getData,Roll=function() return random:NextNumber() end,
		Spawn=task.spawn,Wait=task.wait,Now=os.clock,Warn=warn,
		Publish=function(player,matchId,crates)
			if player.Parent==Players then
				player:SetAttribute('MatchCrateRewardResult',Http:JSONEncode({MatchId=matchId,Crates=crates}))
			end
		end})
	live=service
	local function begin()
		local id=prefix..':'..tostring(Match.Capture())
		if service:Begin(id) then
			info:SetAttribute('MatchCrateRewardMatchId',id)
			for _,player in Players:GetPlayers() do player:SetAttribute('MatchCrateRewardResult',nil) end
		end
		return id
	end
	local function terminal()
		local status=info.Message.Value
		if status~='VICTORY' and status~='GAME OVER' then return end
		local id=begin()
		if service:Complete(id,status=='VICTORY',info.Gamemode.Value,Players:GetPlayers()) then
			for _,record in service.Current do if not record.Saved then service:Retry(record) end end
		end
	end
	table.insert(service.Connections,info.Message.Changed:Connect(terminal))
	table.insert(service.Connections,info.GameRunning.Changed:Connect(function() if info.GameRunning.Value then begin() end end))
	table.insert(service.Connections,Players.PlayerAdded:Connect(function(player) player:SetAttribute('MatchCrateRewardResult',nil) end))
	begin();terminal()
	return service
end

return Service
