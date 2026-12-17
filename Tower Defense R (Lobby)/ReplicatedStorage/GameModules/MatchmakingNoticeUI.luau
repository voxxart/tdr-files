-- Uses accepted party snapshots and visibility signals; no additional requests or polling.
local Notice = {}
Notice.__index = Notice

local function child(object, name) return object and object:FindFirstChild(name) end
local function label(object)
	if not object then return nil end
	if object:IsA('TextLabel') or object:IsA('TextButton') then return object end
	return object:FindFirstChildWhichIsA('TextLabel', true) or object:FindFirstChildWhichIsA('TextButton', true)
end

function Notice:Refresh()
	if not self.Alive then return end
	local party = self.Lobby
	local launching = party ~= nil and (party.Status == 'Reserving' or party.Status == 'Launching' or self.PendingId == party.Id)
	local shown = party ~= nil and not self.Root.Visible
	if self.Frame then self.Frame.Visible = shown end
	if self.Teleport then self.Teleport.Visible = shown and launching end
	if self.StartLabel then self.StartLabel.Text = if launching then 'Teleporting..' else self.StartText end
	if self.StartButton then
		local enabled = party ~= nil and party.HostId == self.API.Player.UserId and party.Status == 'Open' and not launching
		self.StartButton.Active = enabled
		self.StartButton.Interactable = enabled
	end
end

function Notice:Update(party)
	if not self.Alive then return end
	if not party or not self.Lobby or party.Id ~= self.Lobby.Id then self.PendingId = nil end
	if party and (party.Status == 'Reserving' or party.Status == 'Launching') then self.PendingId = nil end
	self.Lobby = party
	local frame = self.Frame
	if frame then
		local settings = party and party.Settings
		local data = settings and self.API.Maps.Maps[settings.Map]
		local reward = settings and self.API.Rules.Reward(settings, self.API.Maps)
		local image = child(frame, 'Icon') or child(frame, 'MapImage')
		if image then image.Image = if data then data.Image else '' end
		self.API.Text(child(frame, 'MapName'), if settings then string.format('%s (%gx Rewards)', settings.Map, reward) else '')
		self.API.Text(child(frame, 'Gamemode'), if settings then string.upper(settings.Mode) .. ' MODE' else '')
		self.API.Text(child(frame, 'PlayerCount'), if settings then tostring(#party.Members) .. '/' .. tostring(settings.MaxPlayers) else '')
		self.API.Text(child(frame, 'RewardMultiplier') or child(frame, 'RewardMutliplier'), if reward then string.format('%gx Rewards', reward) else '')
		if self.API.Difficulty then self.API.Difficulty(child(frame, 'Difficulty'), if data then data.Difficulty else '') end
	end
	self:Refresh()
end

function Notice:SetPending(id, pending)
	if not self.Alive or not self.Lobby or self.Lobby.Id ~= id then return end
	self.PendingId = if pending and self.Lobby.Status == 'Open' then id else nil
	self:Refresh()
end

function Notice:Destroy()
	if not self.Alive then return end
	self:Update(nil)
	self.Alive = false
	for _, connection in self.Connections do connection:Disconnect() end
	table.clear(self.Connections)
	if self.StartButton then
		self.StartButton.Active = self.StartActive
		self.StartButton.Interactable = self.StartInteractable
	end
end

function Notice.Start(api)
	local frame = api.Gui:FindFirstChild('MatchmakingNotice')
	local startButton = api.Button(api.Start)
	local startLabel = label(api.Start)
	local self = setmetatable({API = api, Frame = frame, Root = api.Root, StartButton = startButton,
		StartLabel = startLabel, StartText = startLabel and startLabel.Text,
		StartActive = startButton and startButton.Active, StartInteractable = startButton and startButton.Interactable,
		Teleport = child(frame, 'TeleportNotice'), Alive = true, Connections = {}}, Notice)
	table.insert(self.Connections, api.Root:GetPropertyChangedSignal('Visible'):Connect(function() self:Refresh() end))
	local view = api.Button(child(frame, 'View'))
	if view then
		table.insert(self.Connections, view.Activated:Connect(function()
			if self.Alive and self.Lobby and self.Frame.Visible then api.Open() end
		end))
	end
	self:Update(nil)
	return self
end

return Notice
