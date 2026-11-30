local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local badgeId = 3701817916145720

-- Ensure Events folder exists
local eventsFolder = ReplicatedStorage:FindFirstChild("Events") or Instance.new("Folder", ReplicatedStorage)
eventsFolder.Name = "Events"

-- Create RemoteFunction and RemoteEvent if missing
local checkBadge = eventsFolder:FindFirstChild("CheckBadge") or Instance.new("RemoteFunction", eventsFolder)
checkBadge.Name = "CheckBadge"

local badgeAward = eventsFolder:FindFirstChild("TutBadgeAward") or Instance.new("RemoteEvent", eventsFolder)
badgeAward.Name = "TutBadgeAward"

-- Check badge logic
checkBadge.OnServerInvoke = function(player)
	local success, hasBadge = pcall(function()
		return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
	end)
	return success and hasBadge
end

-- Award badge logic
badgeAward.OnServerEvent:Connect(function(player)
	pcall(function()
		if not BadgeService:UserHasBadgeAsync(player.UserId, badgeId) then
			BadgeService:AwardBadge(player.UserId, badgeId)
		end
	end)
end)
