-- Presentation only: show authored crate frames after the server confirms the save.
local Players=game:GetService('Players')
local Rep=game:GetService('ReplicatedStorage')
local Http=game:GetService('HttpService')
local Catalog=require(Rep:WaitForChild('GameModules'):WaitForChild('CrateDefinitions'))
local player=Players.LocalPlayer
local info=workspace:WaitForChild('Info')
local rewards=script.Parent:WaitForChild('EndScreen'):WaitForChild('Rewards'):WaitForChild('Rewards')
local result
local connections={}
local function update()
	local granted={}
	if info.Message.Value=='VICTORY' and result and result.MatchId==info:GetAttribute('MatchCrateRewardMatchId') then
		for _,id in result.Crates do if type(id)=='string' then granted[id]=true end end
	end
	for id,definition in Catalog do
		local frame=rewards:FindFirstChild(id) or (definition.DisplayName and rewards:FindFirstChild(definition.DisplayName))
		if frame and frame:IsA('GuiObject') then frame.Visible=granted[id]==true end
	end
end
local function read()
	result=nil
	local raw=player:GetAttribute('MatchCrateRewardResult')
	if type(raw)=='string' then
		local ok,decoded=pcall(Http.JSONDecode,Http,raw)
		if ok and type(decoded)=='table' and type(decoded.MatchId)=='string' and type(decoded.Crates)=='table' then result=decoded end
	end
	update()
end
table.insert(connections,player:GetAttributeChangedSignal('MatchCrateRewardResult'):Connect(read))
table.insert(connections,info:GetAttributeChangedSignal('MatchCrateRewardMatchId'):Connect(update))
table.insert(connections,info.Message.Changed:Connect(update))
table.insert(connections,rewards.ChildAdded:Connect(update))
script.Destroying:Connect(function()
	for _,connection in connections do connection:Disconnect() end
end)
read()
