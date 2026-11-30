local Players = game:GetService("Players")

Players.PlayerAdded:Connect(function(player)
	local joinData = player:GetJoinData()
	local teleportData = joinData.TeleportData
	if teleportData and teleportData.Cash then
		print(player.Name, "Rejoined Lobby With", teleportData.Cash, "Cash")
	end
end)

local Players = game:GetService("Players")
local GroupId = 16588351
local MarketPlaceService = game:GetService("MarketplaceService")

Players.PlayerAdded:Connect(function(player)
	player.CharacterAppearanceLoaded:Connect(function(character)

		for i, object in ipairs(character:GetDescendants()) do
			if object:IsA("BasePart") then
				object.CollisionGroup = "Player"
			end
		end
		
		character.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end)
end)