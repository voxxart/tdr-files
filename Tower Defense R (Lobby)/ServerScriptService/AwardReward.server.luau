

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReaperContracts=require(script.Parent.ReaperContractService)


local RewardEvent = ReplicatedStorage:WaitForChild("AwardReward")
local Notification = ReplicatedStorage:WaitForChild("NotifcationSend")
local Towers = ReplicatedStorage:WaitForChild("Towers")
local getDataFunc = ReplicatedStorage:WaitForChild("GetData")


-- SERVER HANDLER
RewardEvent.OnServerEvent:Connect(function(plr, RewardType, RewardName)
	-- Reaper claims must be validated on the server, including forged direct events.
	if RewardName=="Reaper" then
		if RewardType=="Tower" then ReaperContracts.ClaimBound(plr) end
		return
	end
	local PlayerDataModule = _G.ShopServer
	local data = PlayerDataModule.GetPlayerData(plr)
	if not data then return end

	-- Award tower only if not already owned
	if RewardType == "Tower" then
		if not table.find(data.OwnedTowers, RewardName) then
			table.insert(data.OwnedTowers, RewardName)
			ReplicatedStorage.Messages:FireClient(plr, "You have unlocked the " .. RewardName .. " " .. RewardType .. "!  Great Job!")
		end
	elseif RewardType == "NametagFlair" then
		if not table.find(data.OwnedTagFlairs, RewardName) then
			table.insert(data.OwnedTagFlairs, RewardName)
			ReplicatedStorage.Messages:FireClient(plr, "You have unlocked the " .. RewardName .. " " .. RewardType .. "!  Great Job!")
		end
	elseif RewardType == "Skin" then
		if not table.find(data.OwnedSkins, RewardName) then
			table.insert(data.OwnedSkins, RewardName)
			ReplicatedStorage.Messages:FireClient(plr, "You have unlocked the " .. RewardName .. " " .. RewardType .. "!  Great Job!")
		end
	end
end)