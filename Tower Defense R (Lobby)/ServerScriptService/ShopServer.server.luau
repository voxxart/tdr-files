local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ReaperContracts=require(script.Parent.ReaperContractService)
local MAX_SELECTED_TOWERS = 6
local matchmaking

local CURRENT_UPDATE = "V.12.02.26"
local showUpdateLog = ReplicatedStorage:WaitForChild("ShowUpdateLog")

local QuestModules=ReplicatedStorage:WaitForChild("GameModules")
local QuestEngine=require(QuestModules.QuestEngine)
local EventCurrencyConfig=require(QuestModules.EventCurrencyConfig)
local SeasonShopCatalog=require(QuestModules.SeasonShopData)
local CrateProfile=require(QuestModules.CrateProfile)
local function publishEventCurrency(player,playerData)
 local key=SeasonShopCatalog.CurrencyKey or EventCurrencyConfig.CurrencyKey
 if type(key)~='string' or key=='' then return end
 local amount=playerData[key]
 if amount==nil then amount=0 end
 if type(amount)~='number' or amount~=amount or math.abs(amount)==math.huge then return end
 player:SetAttribute('EventCurrencyKey',key)
 player:SetAttribute('EventCurrencyBalance',amount)
end
local QuestCatalogs={Daily=require(QuestModules.DailyQuests),Weekly=require(QuestModules.WeeklyQuests),Achievements=require(QuestModules.AchievementData),Crates=require(QuestModules.CrateDefinitions)}
local database = DataStoreService:GetDataStore("OfficialTDRGameData")
local towers = require(ReplicatedStorage:WaitForChild("TowerShop"))
local SkinModule = require(ReplicatedStorage:WaitForChild("SkinShop"))
local NametagModule = require(ReplicatedStorage.GameModules:WaitForChild("Nametags"))
local levelUpEvent = ReplicatedStorage:WaitForChild("LevelUp")
local BadgeService = game:GetService("BadgeService")
local BP_LEVEL10_BADGE_ID = 4371232165749106

local Events = ReplicatedStorage:WaitForChild("Events")
local NametagEvent = Events:WaitForChild("Nametag")

-- Server -> client acknowledgement / authoritative state.
local NametagResult = Events:FindFirstChild("NametagResult")
if not NametagResult then
	NametagResult = Instance.new("RemoteEvent")
	NametagResult.Name = "NametagResult"
	NametagResult.Parent = Events
end

-- Battle Pass Rewards
local BP_REWARDS = {
	[1] = { coins = 150 },
	[2] = { skin = "Ghost Trooper"},
	[3] = { skin = "Hallow Knifer"},
	[4] = { gems = 85 },
	[5] = {  skin = "Graveyard Mob Farm"},
	[6] = { coins = 500 },
	[7] = { gems = 215 },
	[8] = {  skin = "Necro Scrambler"},
	[9] = {  skin = "Pumpkin Heavy"},
	[10] = { coins = 1450 },
	[11] = { gems = 500 },
	[12] = { skin = "Ghost Demolitionist"},
	[13] = { skin = "Grave Digger Medic"},
	[14] = { coins = 2000 },
	[15] = { gems = 750 },
	[16] = { skin = "Statue Commander"},
}

-- Twitter/Promo Codes
local CODE_REWARDS = {
	--[[ ["RELEASE2026"] = { coins = 500, gems = 150 }, ]]--
	--[[["PATRIOTIC250"] = { nametag = "Patriotic", gems = 250 },]]--
}

-- Helper: normalize BP rewards to set format
local function ensureBPState(playerData)
	playerData.CollectedBattlePassRewards2 = playerData.CollectedBattlePassRewards2 or {}
	local raw = playerData.CollectedBattlePassRewards2
	local hasNumericValues = false
	for _, v in pairs(raw) do
		if type(v) == "number" then hasNumericValues = true break end
	end
	if hasNumericValues then
		local set = {}
		for _, lvl in ipairs(raw) do
			if type(lvl) == "number" then set[lvl] = true end
		end
		playerData.CollectedBattlePassRewards2 = set
		return
	end
	local normalized = {}
	for k, v in pairs(raw) do
		if type(k) == "number" and v then normalized[k] = true end
	end
	playerData.CollectedBattlePassRewards2 = normalized
end

-- Helper: convert set -> array for saving
local function bpSetToArray(bpSet)
	local arr = {}
	for lvl, claimed in pairs(bpSet) do
		if claimed and type(lvl) == "number" then table.insert(arr, lvl) end
	end
	table.sort(arr)
	return arr
end

-- Apply Battle Pass reward
local function applyBPReward(player, playerData, level, reward)
	if not reward then return end
	if reward.coins then playerData.Coins = (playerData.Coins or 0) + reward.coins end
	if reward.gems then playerData.Gems = (playerData.Gems or 0) + reward.gems end
	if reward.shards then playerData.Shards = (playerData.Shards or 0) + reward.shards end
	if reward.skin then playerData.OwnedSkins = playerData.OwnedSkins or {} if not table.find(playerData.OwnedSkins, reward.skin) then table.insert(playerData.OwnedSkins, reward.skin) end end
	if reward.badgeId then
		pcall(function()
			BadgeService:AwardBadge(player.UserId, reward.badgeId)
		end)
	end
end

local function grantUnclaimedBPRewardsUpTo(player, playerData, upToLevel)
	ensureBPState(playerData)
	if not upToLevel or upToLevel < 1 then return end
	for lvl = 1, upToLevel do
		if not playerData.CollectedBattlePassRewards2[lvl] then
			applyBPReward(player, playerData, lvl, BP_REWARDS[lvl])
			playerData.CollectedBattlePassRewards2[lvl] = true
		end
	end
end

local function applyCodeReward(player, playerData, reward)
	if not reward then return end
	if reward.coins then playerData.Coins = (playerData.Coins or 0) + reward.coins end
	if reward.gems then playerData.Gems = (playerData.Gems or 0) + reward.gems end
	if reward.level then playerData.Level = (playerData.Level or 0) + reward.level end
	if reward.nametag then if not table.find(playerData.OwnedTagFlairs, reward.nametag) then table.insert(playerData.OwnedTagFlairs, reward.nametag) end end
end

ReplicatedStorage.Events.BadgeAward.OnServerEvent:Connect(function(player, badgeID)
	local success, err = pcall(function()
		BadgeService:AwardBadge(player.UserId, badgeID)
	end)

	if not success then
		warn("Failed to award badge to " .. player.Name .. ": " .. err)
	end
end)

local data = {}

local function calculateRequiredExp(level)
	if level < 10 then
		return math.round(45 + (level * 4.5))
	elseif level < 40 then
		return math.round(100 + (level * 6))
	else
		return math.round(260 + (level * 3.2))
	end
end

local BP_Currency_REQUIREMENTS = {
	[1] = 170,
	[2] = 290,
	[3] = 455,
	[4] = 660,
	[5] = 910,
	[6] = 1200,
	[7] = 1535,
	[8] = 1915,
	[9] = 2335,
	[10] = 2800,
	[11] = 3305,
	[12] = 3855,
	[13] = 4450,
	[14] = 5085,
	[15] = 5765,
	[16] = 7485,
	[17] = 9950,
}


local function calculateRequiredBPExp(BPLevel)
	return BP_Currency_REQUIREMENTS[BPLevel + 1] or 1000
end

local BadgeService = game:GetService("BadgeService")
local MarketplaceService = game:GetService("MarketplaceService")

local flairMappings = {
	-- UserId specific flairs
	[3106176024] = { "Owner", "QATESTER", "Moderator", "Admin", "King", "Hardcore", "Lovely", "HiddenWave", "Squid", "Final", "Developer", "Contributor", "Colon3", "Patriotic"},
	[3615108978] = {"QATESTER", "Moderator", "Admin"},
	[911591943] = {"QATESTER", "Lovely"},
	[1593556128] = {"QATESTER", "Moderator", "Admin", "ToxicInjection"},
	[1936502819] = {"QATESTER", "Moderator", "Admin"},



	-- BadgeId to flair
	Badges = {
		[1433436900060994] = "Noobicus",
		[4109630051863460] = "Doombringer",
		[4414807599567797] = "Swordmaster",
		[574027632887462] = "Fallen",
		[4371232165749106] = "Retro",
		[3384167215995522] = "Outlaw",
		[3624831419722815] = "EarlyTester",
		[1641598118264359] = "Hallow26",
	},

	-- GamePassId to flair
	GamePasses = {
		[1169435124] = "VIP"
	}
}

function NametagGranting(plr)
	if not plr then return end
	local playerData = data[plr.UserId]
	if not playerData or not playerData.OwnedTagFlairs then return end

	-- Check UserId-specific flairs
	if flairMappings[plr.UserId] then
		for _, flair in ipairs(flairMappings[plr.UserId]) do
			if not table.find(playerData.OwnedTagFlairs, flair) then
				table.insert(playerData.OwnedTagFlairs, flair)
			end
		end
	end

	-- Check badges
	for badgeId, flair in pairs(flairMappings.Badges) do
		local success, hasBadge = pcall(BadgeService.UserHasBadgeAsync, BadgeService, plr.UserId, badgeId)
		if success and hasBadge and not table.find(playerData.OwnedTagFlairs, flair) then
			table.insert(playerData.OwnedTagFlairs, flair)
		end
	end

	-- Check gamepasses
	for passId, flair in pairs(flairMappings.GamePasses) do
		local success, ownsPass = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, plr.UserId, passId)
		if success and ownsPass and not table.find(playerData.OwnedTagFlairs, flair) then
			table.insert(playerData.OwnedTagFlairs, flair)
		end
	end
end
local function LoadData(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local playerData
	local success, err
	for attempt = 1, 5 do
		success, playerData = pcall(function()
			return database:GetAsync(player.UserId)
		end)
		if success then break end
		warn("Attempt "..attempt.." failed for player "..player.Name..": "..tostring(playerData))
		task.wait(1)
	end

	if not success then
		warn("Could not load data for "..player.Name)
		player:Kick("Error loading data. Please rejoin.")
		return
	end

	-- Ensure we have a table
	if type(playerData) ~= "table" then
		playerData = {}
	end

	-- Default player data
	playerData.Coins = playerData.Coins or 150
	playerData.Gems = playerData.Gems or 0
	playerData.Shards = playerData.Shards or 0
	playerData.Level = playerData.Level or 0
	playerData.Wins = playerData.Wins or 0
	playerData.PVPWins = playerData.PVPWins or 0
	playerData.Exp = playerData.Exp or 0
	playerData.Kills = playerData.Kills or 0
	playerData.EventCurrency = playerData.EventCurrency or 0
	playerData.Pumpkins = playerData.Pumpkins or 0
	
	playerData.CandyCanes = playerData.CandyCanes or 0

	playerData.CompletedMaps = playerData.CompletedMaps or {}
	playerData.HighestWaves = playerData.HighestWaves or {}
	
	playerData.LastSeenUpdate = playerData.LastSeenUpdate or ""

	playerData.EasyWins = playerData.EasyWins or 0
	playerData.NormalWins = playerData.NormalWins or 0
	playerData.HardWins = playerData.HardWins or 0
	playerData.InsaneWins = playerData.InsaneWins or 0
	--battlepass section--
	playerData.BattlePassLevel = playerData.BattlePassLevel or 0
	playerData.HalloweenBPLevel1 = playerData.HalloweenBPLevel1 or 0
	playerData.RequiredBattlePassExp = playerData.RequiredBattlePassExp or 0
	playerData.RequiredPumpkins = playerData.RequiredPumpkins or calculateRequiredBPExp(playerData.HalloweenBPLevel1)

	playerData.RequiredExp = playerData.RequiredExp or calculateRequiredExp(playerData.Level)
	playerData.SelectedTowers = playerData.SelectedTowers or {"Trooper"}
	playerData.OwnedTowers = playerData.OwnedTowers or {"Trooper"}
	playerData.OwnedSkins = playerData.OwnedSkins or {}
	playerData.SelectedSkins = playerData.SelectedSkins or {}
	playerData.SkinsHave = playerData.SkinsHave or {}
	playerData.UsedCodes = playerData.UsedCodes or {}
	playerData.UnlockedQuests = playerData.UnlockedQuests or {}
	playerData.Playtime = playerData.Playtime or 0
	playerData.CompletedStandardQuests = playerData.CompletedStandardQuests or {}
	playerData.CollectedBattlePassRewards = playerData.CollectedBattlePassRewards or {}
	playerData.CollectedBattlePassRewards2 = playerData.CollectedBattlePassRewards2 or {}
	playerData.OwnedTagFlairs = playerData.OwnedTagFlairs or {"Default"}
	playerData.EquippedFlairs = playerData.EquippedFlairs
	playerData.UnlockedTimescale = playerData.UnlockedTimescale or 0
	playerData.Dialogue = playerData.Dialogue or 1
	playerData.UiScale = playerData.UiScale or 1
	if type(playerData.EquippedFlairs) == "table" then
		playerData.EquippedFlairs = playerData.EquippedFlairs[1] or "Default"
	elseif type(playerData.EquippedFlairs) ~= "string" then
		playerData.EquippedFlairs = "Default"
	end

	QuestEngine.Ensure(playerData,player.UserId,os.time(),QuestCatalogs)
	data[player.UserId] = playerData

	-- Normalize BP rewards and apply flairs
	ensureBPState(playerData)
	if ReplicatedStorage.Events:FindFirstChild("Nametag") then
		task.spawn(function()
			pcall(function() NametagGranting(player) end)
		end)
	end

	-- Leaderstats
	local Level = Instance.new("IntValue")
	Level.Name = "Level"
	Level.Value = playerData.Level
	Level.Parent = leaderstats
	local Wins = Instance.new("IntValue")
	Wins.Name = "Wins"
	Wins.Value = playerData.Wins
	Wins.Parent = leaderstats

	-- Level up
	local function updateLeaderstats()
		if Level and Wins then
			Level.Value = playerData.Level
			Wins.Value = playerData.Wins
		end
	end

	local function levelUp()
		playerData.RequiredExp = playerData.RequiredExp or calculateRequiredExp(playerData.Level)
		while playerData.Exp >= playerData.RequiredExp do
			playerData.Exp -= playerData.RequiredExp
			playerData.Level += 1
			playerData.RequiredExp = calculateRequiredExp(playerData.Level)
			updateLeaderstats()
			if ReplicatedStorage:FindFirstChild("LevelUp") then
				pcall(function() ReplicatedStorage.LevelUp:FireClient(player) end)
			end
		end
	end

	local function BPlevelUp()
		playerData.RequiredPumpkins = playerData.RequiredPumpkins or calculateRequiredBPExp(playerData.HalloweenBPLevel1)
		if playerData.RequiredPumpkins <= 0 then playerData.RequiredPumpkins = 1 end
		while playerData.Pumpkins >= playerData.RequiredPumpkins do
			playerData.Pumpkins -= playerData.RequiredPumpkins
			playerData.HalloweenBPLevel1 += 1
			playerData.RequiredPumpkins = calculateRequiredBPExp(playerData.HalloweenBPLevel1)
			if playerData.RequiredPumpkins <= 0 then playerData.RequiredPumpkins = 1 end
			ReplicatedStorage.BPLevelUp:FireClient(player)
		end
		grantUnclaimedBPRewardsUpTo(player, playerData, playerData.HalloweenBPLevel1)
	end

	levelUp()
	BPlevelUp()
	publishEventCurrency(player,playerData)
end

-- Robust SaveData
local function SaveData(player)
	local playerData = data[player.UserId]
	if not playerData then return false end

	for attempt = 1, 3 do
		local success, err = pcall(function()
			local stored = database:UpdateAsync(player.UserId, function(oldData)
				local toSave = {}
				for k, v in pairs(playerData) do
					if k == "EquippedFlairs" and type(v) == "table" then
						toSave[k] = v[1] or "Default"
					else
						toSave[k] = v
					end
				end
				if toSave.CollectedBattlePassRewards2 then
					toSave.CollectedBattlePassRewards2 = bpSetToArray(toSave.CollectedBattlePassRewards2)
				end
				toSave.UsedCodes = toSave.UsedCodes or {}
				return CrateProfile.MergeForSave(toSave,oldData)
			end)
			CrateProfile.Sync(playerData,stored)
		end)
		if success then
			publishEventCurrency(player,playerData)
			print("Data saved for "..player.Name)
			return true
		else
			warn("Failed to save data for "..player.Name..": "..tostring(err))
			task.wait(1)
		end
	end
	warn("Could not save data for "..player.Name.." after multiple attempts")
	return false
end

-- Reaper's client contract uses these same server-owned requirements and price.
local reaperContracts=ReaperContracts.Bind({Definition=require(QuestModules.ReaperContract),
 GetData=function(player) return data[player.UserId] end,SaveData=SaveData,Now=os.clock,
 HasBadge=function(player,id) return BadgeService:UserHasBadgeAsync(player.UserId,id) end,
 Publish=function(player)
  if player.Parent~=Players then return end
  local current=data[player.UserId];if not current then return end
  local update=Events:FindFirstChild("UpdateDataUI");if update then update:FireClient(player,current) end
  local refresh=ReplicatedStorage:FindFirstChild("Refresh");if refresh then refresh:FireClient(player) end
 end,
 Notify=function(player)
  if player.Parent==Players then ReplicatedStorage.Messages:FireClient(player,"Purchase","You have unlocked Reaper! Great Job!") end
 end,
})

-- Player leaving
Players.PlayerRemoving:Connect(function(player)
	SaveData(player)
	reaperContracts:Forget(player)
	data[player.UserId] = nil
end)

-- Bind to close
game:BindToClose(function()
	if not RunService:IsStudio() then
		for _, player in pairs(Players:GetPlayers()) do
			task.spawn(function() SaveData(player) end)
		end
	end
end)

-- Connect loading
Players.PlayerAdded:Connect(LoadData)
Players.PlayerAdded:Connect(function(player)
	-- start ticking once their data is loaded
	task.spawn(function()
		-- wait for data to be ready however you normally do it
		while player.Parent do
			task.wait(60) -- every 60 seconds = 1 minute
			if not player.Parent then break end

			local playerData = data[player.UserId]
			if playerData then
				playerData.Playtime += 1 -- 1 = 1 minute
			end
		end
	end)
end)

-- Twitter code redemption
local codeEvent = ReplicatedStorage:WaitForChild("Events"):WaitForChild("CodeEntered")
local codeResult = ReplicatedStorage:WaitForChild("Events"):WaitForChild("CodeResult")

codeEvent.OnServerEvent:Connect(function(player, code)
	local playerData = data[player.UserId]
	if not playerData then return end
	if not code or type(code) ~= "string" then return end

	code = string.upper(code)
	local reward = CODE_REWARDS[code]

	if not reward then
		codeResult:FireClient(player, false, "Invalid code!")
		return
	end

	playerData.UsedCodes = playerData.UsedCodes or {}
	if table.find(playerData.UsedCodes, code) then
		codeResult:FireClient(player, false, "Code already redeemed!")
		ReplicatedStorage.Messages:FireClient(
			player,
			"Error",
			("Code already redeemed!")
		)
		return
	end

	applyCodeReward(player, playerData, reward)
	table.insert(playerData.UsedCodes, code)
	codeResult:FireClient(player, true, "Code redeemed successfully!")
	ReplicatedStorage.Messages:FireClient(
		player,
		"CRedeem",
		("Successfully Redeemed Code! Enjoy your Rewards!")
	)
end)

showUpdateLog.OnServerEvent:Connect(function(player, action, version)
	local playerData = data[player.UserId]

	if action == "Ready" then
		if not playerData then return end

		if playerData.LastSeenUpdate ~= CURRENT_UPDATE then
			showUpdateLog:FireClient(player, CURRENT_UPDATE)
		end

	elseif action == "Viewed" then
		if not playerData then return end
		if version ~= CURRENT_UPDATE then return end

		playerData.LastSeenUpdate = CURRENT_UPDATE
	end
end)

local function getItemStatus(player, itemName)
	local playerData = data[player.UserId]
	if table.find(playerData.SelectedTowers, itemName) then
		return "Equip"
	elseif table.find(playerData.OwnedTowers, itemName) then
		return "Owned"
	else
		return "Sale"
	end
end

function getSkinStatus(playerData, skinName)
	if table.find(playerData.SelectedSkins, skinName) then
		return "Equip"
	elseif table.find(playerData.OwnedSkins, skinName) then
		return "Owned"
	else
		return "Sale"
	end
end
ReplicatedStorage.InteractItem.OnServerInvoke = function(player, itemName)
	local shopItem = towers[itemName]
	local playerData = data[player.UserId]
	if shopItem and playerData then
		ReplicatedStorage.GuiInteracted:FireClient(player)
		local status = getItemStatus(player, itemName)
		if itemName=="Reaper" and status=="Sale" then return playerData end

		if status == "Sale" and shopItem.Price <= playerData.Coins and shopItem.GemTower == false then
			-- purchase
			playerData.Coins -= shopItem.Price
			table.insert(playerData.OwnedTowers, shopItem.Name)
		elseif status == "Sale" and shopItem.Price <= playerData.Gems and shopItem.GemTower == true then
			-- purchase
			playerData.Gems -= shopItem.Price
			table.insert(playerData.OwnedTowers, shopItem.Name)

		elseif status == "Owned" then
			-- equip the tower
			table.insert(playerData.SelectedTowers, shopItem.Name)
			if #playerData.SelectedTowers > MAX_SELECTED_TOWERS then
				table.remove(playerData.SelectedTowers, 1)
			end

		elseif status == "Equip" then
			-- unselect the tower (if more than 1 selected)
			if #playerData.SelectedTowers > 0 then
				local towerToRemove = table.find(playerData.SelectedTowers, itemName)
				table.remove(playerData.SelectedTowers, towerToRemove)
			end
		end

		return playerData
	else
		warn("Tower/player data does not exist")
	end

	return false
end

ReplicatedStorage.InteractSkin.OnServerInvoke = function(player, skinName)
	local playerData = data[player.UserId]
	if not playerData then
		warn("Player data not found for", player.Name)
		return false
	end

	ReplicatedStorage.GuiInteracted:FireClient(player)

	-- Find the skin and original tower
	local towerName, skinData
	for tName, skins in pairs(SkinModule) do
		for sKey, sData in pairs(skins) do
			if sData.SkinName == skinName then
				towerName = tName
				skinData = sData
				break
			end
		end
		if skinData then break end
	end

	if not skinData then
		warn("Skin not found:", skinName)
		return false
	end

	-- Ensure player owns the original tower
	if not table.find(playerData.OwnedTowers, towerName) then
		warn("Player does not own original tower:", towerName)
		return false
	end

	local status = getSkinStatus(playerData, skinName)

	if status == "Sale" then
		-- Purchase logic
		if skinData.GemTower then
			if playerData.Gems >= skinData.Price then
				playerData.Gems -= skinData.Price
				if not table.find(playerData.OwnedSkins, skinName) then
					table.insert(playerData.OwnedSkins, skinName)
				end
			else
				warn("Not enough Gems for skin:", skinName)
			end
		else
			if playerData.Coins >= skinData.Price then
				playerData.Coins -= skinData.Price
				if not table.find(playerData.OwnedSkins, skinName) then
					table.insert(playerData.OwnedSkins, skinName)
				end
			else
				warn("Not enough Coins for skin:", skinName)
			end
		end

	elseif status == "Owned" then
		-- Equip logic (one skin per tower)
		for i = #playerData.SelectedSkins, 1, -1 do
			local selectedSkin = playerData.SelectedSkins[i]
			for _, sData in pairs(SkinModule[towerName]) do
				if sData.SkinName == selectedSkin then
					table.remove(playerData.SelectedSkins, i)
					break
				end
			end
		end

		-- Equip the new skin
		table.insert(playerData.SelectedSkins, skinName)

	elseif status == "Equip" then
		-- Unequip
		local idx = table.find(playerData.SelectedSkins, skinName)
		if idx then
			table.remove(playerData.SelectedSkins, idx)
		end
	end

	return playerData
end
ReplicatedStorage.GetData.OnServerInvoke = function(player)
	local playerData=data[player.UserId]
	if playerData then publishEventCurrency(player,playerData) end
	return playerData
end

-- ============================================================
-- NAMETAG PURCHASE / EQUIP
--
-- Client sends ONLY the tag key.
-- Price, currency, ownership and unlock type are all checked here.
-- Buying mirrors tower-shop behavior:
--     Sale    -> buy only
--     Owned   -> equip
--     Equipped-> no-op
-- ============================================================

local NametagRequestTimes = {}

local function normalizeNametagPurchaseType(value)
	local purchaseType = string.lower(tostring(value or "Coins"))

	if purchaseType == "coin" or purchaseType == "coins" then
		return "Coins"
	elseif purchaseType == "gem" or purchaseType == "gems" then
		return "Gems"
	elseif purchaseType == "badge" then
		return "Badge"
	elseif purchaseType == "exclusive" then
		return "Exclusive"
	elseif purchaseType == "quest" then
		return "Quest"
	end

	return tostring(value or "Coins")
end

local function ownsNametag(playerData, tagKey)
	playerData.OwnedTagFlairs =
		playerData.OwnedTagFlairs
		or {"Default"}

	if tagKey == "Default" then
		return true
	end

	return table.find(
		playerData.OwnedTagFlairs,
		tagKey
	) ~= nil
end

local function addOwnedNametag(playerData, tagKey)
	playerData.OwnedTagFlairs =
		playerData.OwnedTagFlairs
		or {"Default"}

	if not table.find(playerData.OwnedTagFlairs, tagKey) then
		table.insert(playerData.OwnedTagFlairs, tagKey)
	end
end

local function safeNametagPrice(value)
	local price = tonumber(value) or 0

	if price ~= price
		or price == math.huge
		or price == -math.huge
	then
		return nil
	end

	return math.max(0, math.floor(price))
end

local function sendNametagResult(
	plr,
	success,
	playerData,
	message,
	tagKey,
	action
)
	NametagResult:FireClient(
		plr,
		success,
		playerData,
		message,
		tagKey,
		action
	)
end

NametagEvent.OnServerEvent:Connect(function(plr, tagKey)
	if typeof(tagKey) ~= "string" then
		return
	end

	-- Cheap anti-spam / double-click protection.
	local now = os.clock()
	local previous = NametagRequestTimes[plr]

	if previous and now - previous < 0.12 then
		return
	end

	NametagRequestTimes[plr] = now

	local playerData = data[plr.UserId]
	local definition = NametagModule[tagKey]

	if not playerData or not definition then
		sendNametagResult(
			plr,
			false,
			playerData,
			"Invalid nametag.",
			tagKey,
			"Rejected"
		)
		return
	end

	playerData.OwnedTagFlairs =
		playerData.OwnedTagFlairs
		or {"Default"}

	if not table.find(playerData.OwnedTagFlairs, "Default") then
		table.insert(playerData.OwnedTagFlairs, "Default")
	end

	if typeof(playerData.EquippedFlairs) ~= "string" then
		playerData.EquippedFlairs = "Default"
	end

	local purchaseType =
		normalizeNametagPurchaseType(
			definition.PurchaseType
		)

	local owned = ownsNametag(playerData, tagKey)

	-- --------------------------------------------------------
	-- SALE -> PURCHASE ONLY
	-- --------------------------------------------------------
	if not owned then
		if purchaseType == "Coins" then
			local price = safeNametagPrice(definition.Price)

			if price == nil
				or (playerData.Coins or 0) < price
			then
				sendNametagResult(
					plr,
					false,
					playerData,
					"Not enough Coins.",
					tagKey,
					"Rejected"
				)
				return
			end

			playerData.Coins -= price
			addOwnedNametag(playerData, tagKey)

		elseif purchaseType == "Gems" then
			local price = safeNametagPrice(definition.Price)

			if price == nil
				or (playerData.Gems or 0) < price
			then
				sendNametagResult(
					plr,
					false,
					playerData,
					"Not enough Gems.",
					tagKey,
					"Rejected"
				)
				return
			end

			playerData.Gems -= price
			addOwnedNametag(playerData, tagKey)

		elseif purchaseType == "Badge" then
			-- Hidden on the client until owned, but verify again here so an
			-- exploiter cannot forge ownership.
			local badgeId = tonumber(definition.ProductId) or 0

			if badgeId <= 0 then
				sendNametagResult(
					plr,
					false,
					playerData,
					"Badge requirement not configured.",
					tagKey,
					"Rejected"
				)
				return
			end

			local ok, hasBadge = pcall(
				BadgeService.UserHasBadgeAsync,
				BadgeService,
				plr.UserId,
				badgeId
			)

			if not ok or not hasBadge then
				sendNametagResult(
					plr,
					false,
					playerData,
					"Badge not owned.",
					tagKey,
					"Rejected"
				)
				return
			end

			addOwnedNametag(playerData, tagKey)

		elseif purchaseType == "Exclusive"
			or purchaseType == "Quest"
		then
			-- These can ONLY be granted by your existing server reward systems.
			sendNametagResult(
				plr,
				false,
				playerData,
				"Nametag is locked.",
				tagKey,
				"Rejected"
			)
			return

		else
			sendNametagResult(
				plr,
				false,
				playerData,
				"Unsupported purchase type.",
				tagKey,
				"Rejected"
			)
			return
		end

		if ReplicatedStorage:FindFirstChild("GuiInteracted") then
			ReplicatedStorage.GuiInteracted:FireClient(plr)
		end

		sendNametagResult(
			plr,
			true,
			playerData,
			"Purchased.",
			tagKey,
			"Purchased"
		)

		task.spawn(function()
			SaveData(plr)
		end)

		return
	end

	-- --------------------------------------------------------
	-- ALREADY EQUIPPED -> NO-OP
	-- --------------------------------------------------------
	if playerData.EquippedFlairs == tagKey then
		sendNametagResult(
			plr,
			true,
			playerData,
			"Already equipped.",
			tagKey,
			"AlreadyEquipped"
		)
		return
	end

	-- --------------------------------------------------------
	-- OWNED -> EQUIP
	-- --------------------------------------------------------
	playerData.EquippedFlairs = tagKey

	if ReplicatedStorage:FindFirstChild("GuiInteracted") then
		ReplicatedStorage.GuiInteracted:FireClient(plr)
	end

	sendNametagResult(
		plr,
		true,
		playerData,
		"Equipped.",
		tagKey,
		"Equipped"
	)

	task.spawn(function()
		SaveData(plr)
	end)
end)

Players.PlayerRemoving:Connect(function(plr)
	NametagRequestTimes[plr] = nil
end)


ReplicatedStorage.Refresh.OnServerEvent:Connect(function(plr)
	ReplicatedStorage.Refresh:FireClient(plr)
end)


-- ============================================================
-- CONTRACT PURCHASES (SERVER-AUTHORITATIVE)
-- Fill in the real prices below. nil deliberately blocks purchasing.
-- IDs MUST match ShopClient's CONTRACTS[].unlock values.
-- ============================================================
local CONTRACT_PRICES = {
	["Golden Heavy"] = {currency = "Coins", price = 52500},
	["Golden Outlaw"] = {currency = "Coins", price = 37500},
	["Golden Pistoleer"] = {currency = "Coins", price = nil},
	["Outlaw"] = {currency = "Coins", price = 7500},
	["Tree"] = {currency = "Coins", price = 2500},
	["War Machine"] = {currency = "Gems", price = 15000},
	["CommanderFlair"] = {currency = "Coins", price = nil},
	["Colon3Quest"] = {currency = "Coins", price = nil},
	["HARDCORE"] = {currency = "Coins", price = nil},
}

local contractPurchaseLocks = {}

ReplicatedStorage.PurchaseQuest.OnServerInvoke = function(player, itemName)
	if typeof(itemName) ~= "string" then return false end
	if itemName=="Reaper" then return ReaperContracts.PurchaseBound(player) end
	local playerData = data[player.UserId]
	if not playerData then return false end

	local config = CONTRACT_PRICES[itemName]
	if not config then
		warn("PurchaseQuest: unknown contract:", itemName)
		return false
	end

	playerData.UnlockedQuests = playerData.UnlockedQuests or {}
	if table.find(playerData.UnlockedQuests, itemName) then
		return true
	end

	local price = config.price
	local currency = config.currency
	if typeof(price) ~= "number" or price < 0 or price ~= price
		or price == math.huge or price % 1 ~= 0
		or (currency ~= "Coins" and currency ~= "Gems") then
		warn("PurchaseQuest: configure a valid price and currency for", itemName)
		return false
	end

	if contractPurchaseLocks[player.UserId] then return false end
	contractPurchaseLocks[player.UserId] = true

	local ok, purchased = pcall(function()
		-- All values are read from server config; client price/currency are ignored.
		if table.find(playerData.UnlockedQuests, itemName) then return true end
		if (tonumber(playerData[currency]) or 0) < price then return false end

		playerData[currency] -= price
		table.insert(playerData.UnlockedQuests, itemName)
		-- Existing server SaveData persists both the currency and unlock.
		SaveData(player)
		return true
	end)

	contractPurchaseLocks[player.UserId] = nil
	if not ok then
		warn("PurchaseQuest failed for", player.Name, itemName, purchased)
		return false
	end
	if purchased then
		local updateEvent = ReplicatedStorage:FindFirstChild("Events")
		updateEvent = updateEvent and updateEvent:FindFirstChild("UpdateDataUI")
		if updateEvent then updateEvent:FireClient(player, playerData) end
	end
	return purchased == true
end

-- Standard achievements are now validated by QuestSystem.Service.

ReplicatedStorage.GetPlayerProfile.OnServerInvoke = function(player, targetPlayer)
	if type(targetPlayer)=="number" then return matchmaking and matchmaking:GetProfile(player,targetPlayer) end
	if not targetPlayer or not targetPlayer:IsA("Player") then
		return nil
	end

	local targetData = data[targetPlayer.UserId]

	if not targetData then
		return nil
	end

	return {
		Username = targetPlayer.Name,
		DisplayName = targetPlayer.DisplayName,

		Wins = targetData.Wins or 0,
		Level = targetData.Level or 0,

		EasyWins = targetData.EasyWins or 0,
		NormalWins = targetData.NormalWins or 0,
		HardWins = targetData.HardWins or 0,

		CompletedMaps = targetData.CompletedMaps or {},
		HighestWaves = targetData.HighestWaves or {},

		-- Equipped towers
		SelectedTowers = targetData.SelectedTowers or {},
		SelectedSkins = targetData.SelectedSkins or {},
	}
end

ReplicatedStorage.Events.TowerAward.OnServerInvoke = function(player, itemName)
	print(player)
	local playerData = data[player.UserId]
	if not playerData then return end
	if table.find(playerData.OwnedTowers, itemName) then
		return true
	end

	print("Issue Found")
	print(player, itemName)


	table.insert(playerData.OwnedTowers, itemName)
	print("Stopped Here: 1")
	SaveData(player)
	return true
end


ReplicatedStorage.Events.UnlockTimescaleEvent.OnServerInvoke = function(player, useGems)
	local playerData = data[player.UserId]
	if not playerData then
		return false
	end

	-- already owned
	if playerData.UnlockedTimescale >= 1 then
		return true
	end

	-- must use gems only
	if useGems ~= true then
		return false
	end

	local COST = 500

	if playerData.Gems < COST then
		return false
	end

	-- apply purchase
	playerData.Gems -= COST
	playerData.UnlockedTimescale = 1

	-- sync attributes (IMPORTANT for UI systems)
	player:SetAttribute("Gems", playerData.Gems)
	player:SetAttribute("UnlockedTimescale", 1)

	-- save safely
	task.spawn(function()
		SaveData(player)
	end)

	ReplicatedStorage.Messages:FireClient(
		player,
		"Purchase",
		"Successfully Purchased Timescale!"
	)

	return true
end

local PRODUCTS = {
	[1938546160] = {
		name = "500 Coins",
		give = function(playerData)
			playerData.Coins += 500
		end
	},

	[1938547065] = {
		name = "1,100 Coins",
		give = function(playerData)
			playerData.Coins += 1100
		end
	},

	[1938547266] = {
		name = "4,500 Coins",
		give = function(playerData)
			playerData.Coins += 4500
		end
	},

	[1938547713] = {
		name = "10,000 Coins",
		give = function(playerData)
			playerData.Coins += 10000
		end
	},
	[3543304913] = {
		name = "200 Gems",
		give = function(playerData)
			playerData.Gems += 200
		end
	},
	[3543307532] = {
		name = "500 Gems",
		give = function(playerData)
			playerData.Gems += 500
		end
	},
	[3543308136] = {
		name = "1,250 Gems",
		give = function(playerData)
			playerData.Gems += 1250
		end
	},
	[3543308326] = {
		name = "4,000 Gems",
		give = function(playerData)
			playerData.Gems += 4000
		end
	},
}

-- One receipt owner for crates and the existing currency products.
local crateService=require(script.Parent.CrateService).Start(function(player) return data[player.UserId] end,database,PRODUCTS,script)
MarketplaceService.ProcessReceipt = function(receiptInfo)
 local player=Players:GetPlayerByUserId(receiptInfo.PlayerId)
 if not player or not data[player.UserId] then return Enum.ProductPurchaseDecision.NotProcessedYet end
 local granted,duplicate=crateService:Receipt(player,receiptInfo)
 if not granted then return Enum.ProductPurchaseDecision.NotProcessedYet end
 if not duplicate then
  local product=PRODUCTS[receiptInfo.ProductId]
  ReplicatedStorage.Messages:FireClient(player,"Purchase",if product then ("Successfully Purchased %s! Thank you!"):format(product.name) else "Crate added to your inventory!")
 end
 return Enum.ProductPurchaseDecision.PurchaseGranted
end

_G.ShopServer = {
	GetPlayerData = function(player)
		return data[player.UserId]
	end,
	SavePlayerData = SaveData
}



require(script.Parent.QuestSystem.Service).Start(function(player) return data[player.UserId] end,SaveData)

require(script.Parent.SeasonShopService).Start(function(player) return data[player.UserId] end,SaveData,function(player,playerData)
 publishEventCurrency(player,playerData)
 for _,key in {"CandyCanes","Coins","Gems"} do player:SetAttribute(key,playerData[key] or 0) end
 ReplicatedStorage.Refresh:FireClient(player)
end)

matchmaking=require(script.Parent.Matchmaking.Service).Start(function(player) return data[player.UserId] end,SaveData)
