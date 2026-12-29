local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local QuestModules=ReplicatedStorage:WaitForChild("GameModules")
local QuestEngine=require(QuestModules.QuestEngine)
local CrateProfile=require(QuestModules.CrateProfile)
local HiddenRules=require(QuestModules:WaitForChild("HiddenWaveRules"))
local QuestCatalogs={Daily=require(QuestModules.DailyQuests),Weekly=require(QuestModules.WeeklyQuests),Achievements=require(QuestModules.AchievementData),Crates=require(QuestModules.CrateDefinitions)}
local database = DataStoreService:GetDataStore("OfficialTDRGameData")
local events = ReplicatedStorage:WaitForChild("Events")

local exitEvent = events:WaitForChild("ExitGame")
local GetMedalStatus = ReplicatedStorage.Functions:WaitForChild("GetMedalStatus")

local MatchRewards = require(game.ServerScriptService.Simulation.MatchRewards)
local ModifierRewards = require(game.ServerScriptService.Simulation.ModifierRewards)
local Match = require(game.ServerScriptService.Simulation.MatchService)
local QuestMetrics=require(game.ServerScriptService.Simulation.QuestMetrics)
local data = {}
local loading={}
local ProfileLoader=require(game.ServerScriptService.Simulation.ProfileLoader)
local randomLoad=Random.new()
local freshRead=DataStoreGetOptions.new();freshRead.UseCache=false
local MatchCrates=require(game.ServerScriptService.Simulation.MatchCrateRewards).Start(function(player) return data[player.UserId] end,database)
local disconnectSaves = 0
local EventWallet = require(game.ServerScriptService.EventCurrencySystem.Wallet)
EventWallet.Bind(function(player) return data[player.UserId] end)
local TimescalePurchase = require(game.ServerScriptService.TimescaleSystem.Purchase)
TimescalePurchase.Bind(function(player) return data[player.UserId] end)

------------------------------------------------
-- LOAD DATA
------------------------------------------------
local function LoadData(player)
 if loading[player] or data[player.UserId] or player.Parent~=Players then return end
 loading[player]=true
 player:SetAttribute('DataLoaded',false)
 player:SetAttribute('DataLoadState','Loading')
 local success,playerData,loadError=ProfileLoader.Read({
  Read=function() return database:GetAsync(tostring(player.UserId),freshRead) end,
  Present=function() return player.Parent==Players end,Now=os.clock,Wait=task.wait,
  Jitter=function() return randomLoad:NextNumber(0,.4) end,
  Budget=function() return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetAsync)>0 end,
  Report=function(attempt,message) warn('Profile load retry',player.UserId,attempt,message) end,
 })
 if player.Parent~=Players then loading[player]=nil;return end
 if success then
		local defaults = {
				Coins = 150,
				Gems = 0,
				UnlockedTimescale = 0,
				Shards = 0,
				Level = 0,
				Wins = 0,
				Losses = 0,
				ModifierWins = {},
				PVPWins = 0,
				Exp = 0,

				EasyWins = 0,
				NormalWins = 0,
				HardWins = 0,
				InsaneWins = 0,
				Kills = 0,

				EventCurrency = 0,
				Dialogue = 1,
				UiScale = 1,
				
				Pumpkins = 0,
				HalloweenBPLevel1 = 0,
				RequiredPumpkins = 0,

				BattlePassLevel = 0,
				RequiredBattlePassExp = 0,
				RequiredExp = 0,

				SelectedTowers = {"Trooper"},
				OwnedTowers = {"Trooper"},

				SelectedMoonEventTowers = {
					"Golden Juggernaut",
					"Golden Shotgunner",
					"Marksman",
					"General",
					"DJ"
				},

				OwnedSkins = {},
				SelectedSkins = {},
				SkinsHave = {},

				UsedCodes = {},
				CollectedBattlePassRewards = {},

				OwnedQuests = {},
				ClaimableQuests = {},

				OwnedTagFlairs = {},
				EquippedFlairs = {},
				Playtime = 0,

				-- MAP DATA
				CompletedMaps = {},
				HighestWaves = {},
			}
  playerData=playerData or {}
  for key,value in defaults do if playerData[key]==nil then playerData[key]=value end end

		-- Make sure older player data gets these tables
		-- without deleting or overwriting their existing data.
		if not playerData.CompletedMaps then
			playerData.CompletedMaps = {}
		end

		if not playerData.HighestWaves then
			playerData.HighestWaves = {}
		end

		playerData.Losses = playerData.Losses or 0
		playerData.ModifierWins = playerData.ModifierWins or {}
		QuestEngine.Ensure(playerData,player.UserId,os.time(),QuestCatalogs)
	data[player.UserId] = playerData
		MatchCrates:Loaded(player)
		EventWallet.Publish(player)
		TimescalePurchase.Publish(player)
  loading[player]=nil
  player:SetAttribute('DataLoadState','Loaded')
  player:SetAttribute('DataLoaded',true)
	else
  loading[player]=nil
  player:SetAttribute('DataLoadState','Failed')
  warn('Profile load failed',player.UserId,loadError)
		player:Kick("Data failed to load. Please rejoin; your saved data has not been overwritten.")
	end
end

Players.PlayerAdded:Connect(function(player) task.spawn(LoadData,player) end)
for _,player in Players:GetPlayers() do task.spawn(LoadData,player) end
local playtimeWorkers={}
local function trackPlaytime(player)
 if playtimeWorkers[player] then return end
 playtimeWorkers[player]=true
 task.spawn(function()
  while player.Parent==Players do
   task.wait(60)
   if player.Parent~=Players then break end
   local current=data[player.UserId]
   if current then current.Playtime+=1 end
  end
  playtimeWorkers[player]=nil
 end)
end
Players.PlayerAdded:Connect(trackPlaytime)
for _,player in Players:GetPlayers() do trackPlaytime(player) end

------------------------------------------------
-- ANTI DOUBLE REWARD LOCK
------------------------------------------------
local rewardLock = {}

------------------------------------------------
-- MAIN SAVE + REWARD FUNCTION
------------------------------------------------
local function saveData(player)
	local currencyVersion = EventWallet.Version(player)
	local timescaleVersion = TimescalePurchase.Version(player)
	local playerData = data[player.UserId]
	if not playerData then return end

	------------------------------------------------
	-- HARD LOCK (prevents double reward bug)
	------------------------------------------------
	QuestEngine.Ensure(playerData,player.UserId,os.time(),QuestCatalogs)
	local generation = Match.Capture()
	if rewardLock[player.UserId] == generation then return end
	rewardLock[player.UserId] = generation

	------------------------------------------------
	-- GAME STATE
	------------------------------------------------
	local info = workspace.Info
	local wave = info.Wave.Value
	local difficulty = info.Gamemode.Value
	local isTriumph = info.Message.Value == "VICTORY"
	wave = HiddenRules.RewardWave(wave, info:GetAttribute("HiddenWaveStarted") == true, isTriumph)
	local modeBonus = workspace.Info.DifficultyMultiplier
	local modifierPolicy = ModifierRewards.Read(info:WaitForChild("Modifiers"))
	local queuedMultiplier=info:GetAttribute("MatchmakingRewardMultiplier")
	if type(queuedMultiplier)=="number" then
		modeBonus={Value=1}
		modifierPolicy.Multiplier=math.max(0,queuedMultiplier)
	end
	local eligibleWin = isTriumph and not modifierPolicy.Reducing
	
	------------------------------------------------
	-- MAP PROGRESS
	------------------------------------------------

	local mapName = workspace.Map:FindFirstChildOfClass("Folder").Name

	-- Make sure these tables exist
	playerData.CompletedMaps = playerData.CompletedMaps or {}
	playerData.HighestWaves = playerData.HighestWaves or {}
	
	------------------------------------------------
	-- FIRST TIME MEDAL
	------------------------------------------------

	local isFirstTimeMedal = false

	if eligibleWin then

		local mapData =
			playerData.CompletedMaps[mapName]

		if not mapData then
			mapData = {}
			playerData.CompletedMaps[mapName] = mapData
		end

		-- Only Easy / Normal / Hard currently have medals
		if difficulty == "Easy"
			or difficulty == "Normal"
			or difficulty == "Hard"
		then

			if mapData[difficulty] ~= true then
				isFirstTimeMedal = true
			end

		end

	end

	------------------------------------------------
	-- HIGHEST WAVE
	------------------------------------------------
	-- This is NOT mode-specific.
	-- It only cares about the highest wave reached
	-- on this map across every mode.

	local currentHighestWave = playerData.HighestWaves[mapName] or 0

	if wave > currentHighestWave then
		playerData.HighestWaves[mapName] = wave
	end

	------------------------------------------------
	-- COMPLETED MAP
	------------------------------------------------
	-- Only mark the specific map + mode as completed
	-- when the player actually triumphs.

	------------------------------------------------
	-- COMPLETED MAP
	------------------------------------------------
	-- Only mark after determining whether this
	-- was a first-time medal.

	if eligibleWin then

		if not playerData.CompletedMaps[mapName] then
			playerData.CompletedMaps[mapName] = {}
		end

		playerData.CompletedMaps[mapName][difficulty] = true

	end

	------------------------------------------------
	-- MULTIPLIER SYSTEM
	------------------------------------------------
	------------------------------------------------
	-- REWARD STORAGE
	------------------------------------------------
	local Coins, Exp, Gems = 0, 0, 0
	local BattlePass = 0

	------------------------------------------------
	-- EASY
	------------------------------------------------
	if difficulty == "Easy" then

		if wave <= 5 then
			Coins = math.floor(3 * wave)
			Exp = math.round(0.75 * wave)
			BattlePass = 0
		elseif wave <= 10 then
			Coins = math.floor(5 * wave)
			Exp = math.round(1.25 * wave)
			BattlePass = 25
		elseif wave <= 15 then
			Coins = math.floor(7 * wave)
			Exp = math.round(2 * wave)
			BattlePass = 55
		elseif wave <= 18 then
			Coins = math.floor(9 * wave)
			Exp = math.round(2.75 * wave)
			BattlePass = 80
		elseif wave <= 20 then
			Coins = math.floor(11 * wave)
			Exp = math.round(3.5 * wave)
			BattlePass = 95
		end


		if isTriumph then
			Coins = math.round(210 * modeBonus.Value)
			Exp = math.round(75 * modeBonus.Value)
			Gems = math.round(20 * modeBonus.Value)
			BattlePass = 110
		end



		------------------------------------------------
		-- NORMAL
		------------------------------------------------
	elseif difficulty == "Normal" then

		if wave <= 7 then
			Coins = math.floor(4 * wave)
			Exp = math.round(0.75 * wave)

		elseif wave <= 13 then
			Coins = math.floor(7 * wave)
			Exp = math.round(1.25 * wave)
			BattlePass = 60
		elseif wave <= 19 then
			Coins = math.floor(10 * wave)
			Exp = math.round(1.75 * wave)
			BattlePass = 100
		elseif wave <= 23 then
			Coins = math.floor(13 * wave)
			Exp = math.round(2.25 * wave)
			BattlePass = 125
		elseif wave <= 26 then
			Coins = math.floor(15 * wave)
			Exp = math.round(2.75 * wave)
			BattlePass = 150
		end


		if isTriumph then
			Coins = math.round(500 * modeBonus.Value)
			Exp = math.round(175 * modeBonus.Value)
			Gems = math.round(45 * modeBonus.Value)
			BattlePass = 175
		end



		------------------------------------------------
		-- HARD
		------------------------------------------------
	elseif difficulty == "Hard" then

		if wave <= 8 then
			Coins = math.floor(4 * wave)
			Exp = math.round(1 * wave)
			BattlePass = 15
		elseif wave <= 15 then
			Coins = math.floor(7 * wave)
			Exp = math.round(1.75 * wave)
			BattlePass = 60
		elseif wave <= 22 then
			Coins = math.floor(11 * wave)
			Exp = math.round(2.5 * wave)
			BattlePass = 110
		elseif wave <= 28 then
			Coins = math.floor(15 * wave)
			Exp = math.round(3.25 * wave)
			BattlePass = 140
		elseif wave <= 32 then
			Coins = math.floor(20 * wave)
			Exp = math.round(4 * wave)
			BattlePass = 170
		end


		if isTriumph then
			Coins = math.round(1050 * modeBonus.Value)
			Exp = math.round(295 * modeBonus.Value)
			Gems = math.round(80 * modeBonus.Value)
			BattlePass = 200
		end

		------------------------------------------------
		-- INSANE
		------------------------------------------------
	elseif difficulty == "Insane" then
		if wave <= 10 then
			Coins = math.floor(8 * wave)
			Exp = math.floor(1 * wave)
		elseif wave <= 26 then
			Coins = math.floor(10 * wave)
			Exp = math.floor(3 * wave)
		end

		if isTriumph then
			Coins = math.round(1450 * modeBonus.Value)
			Exp = math.round(7.25 * wave * 1.52 * modeBonus.Value)
			Gems = math.round(120 * modeBonus.Value)
		end

		------------------------------------------------
		-- CHAOS
		------------------------------------------------
	elseif difficulty == "Chaos" then
		if wave <= 10 then
			Coins = math.floor(8 * wave)
			Exp = math.floor(1 * wave)
		elseif wave <= 26 then
			Coins = math.floor(10 * wave)
			Exp = math.floor(3 * wave)
		end

		if isTriumph then
			Coins = math.round(2150 * modeBonus.Value)
			Exp = math.round(8.25 * wave * 1.52 * modeBonus.Value)
			Gems = math.round(175 * modeBonus.Value)
		end

		------------------------------------------------
		-- HARDCORE
		------------------------------------------------
	elseif difficulty == "Hardcore" then
		if wave <= 10 then
			Exp = math.floor(1 * wave)
		elseif wave <= 26 then
			Exp = math.floor(3 * wave)
		end

		if isTriumph then
			Exp = math.round(12.25 * wave * 4.52 * modeBonus.Value)
			Gems = math.round(3450 * modeBonus.Value)
		end
	end

	------------------------------------------------
	-- Every payout uses the same modifier policy, never only triumph rewards.
	Coins = ModifierRewards.Apply(Coins, modifierPolicy)
	Exp = ModifierRewards.Apply(Exp, modifierPolicy)
	Gems = ModifierRewards.Apply(Gems, modifierPolicy)
	BattlePass = ModifierRewards.Apply(BattlePass, modifierPolicy)

	-- XP GAMEPASS BONUS
	------------------------------------------------
	local function ownsPass(player)
		local success, hasPass = pcall(function()
			return game:GetService("MarketplaceService"):UserOwnsGamePassAsync(player.UserId, 1169435124)
		end)
		return success and hasPass
	end

	if ownsPass(player) then
		Exp = math.round(Exp * 1.25)
	end
	
	------------------------------------------------
	-- FIRST TIME MEDAL BONUS
	------------------------------------------------

	if isFirstTimeMedal then

		Coins = math.round(Coins * 1.40)
		Exp = math.round(Exp * 1.40)
		Gems = math.round(Gems * 1.40)

	end

	local secretCoins, secretGems = HiddenRules.VictoryBonus(info:GetAttribute("HiddenWaveWon") == true, isTriumph, modifierPolicy.Multiplier)
	Coins += secretCoins
	Gems += secretGems

	------------------------------------------------
	-- APPLY DATA
	------------------------------------------------
	local mapObject=workspace.Map:FindFirstChildOfClass("Folder")
	local mapDifficulty=mapObject and mapObject:FindFirstChild("Difficulty")
	local reduced=info.Modifiers:FindFirstChild("Reduced Placement")
 local function activeModifier(name) local flag=info.Modifiers:FindFirstChild(name);return flag and flag.Value==true end
 local base=mapObject and mapObject:FindFirstChild('Base')
 local baseStats=base and base:FindFirstChild('EnemyStats')
 local baseHealth=baseStats and baseStats:FindFirstChild('Health')
	QuestMetrics.Commit(player,playerData,{Win=eligibleWin,Mode=difficulty,Map=mapName,
	 HardMap=mapDifficulty and mapDifficulty.Value=="Hard",ReducedPlacement=reduced and reduced.Value==true,
	 AnyModifier=#modifierPolicy.Enabled>0,MapDifficulty=mapDifficulty and mapDifficulty.Value,
 LastLife=activeModifier('Last Life'),DeathWish=activeModifier('Death Wish'),BuffedEnemies=activeModifier('Buffed Enemies'),
 BaseHealth=baseHealth and baseHealth.Value})
	Exp = MatchRewards.ApplyXP(Exp)
	playerData.Coins += Coins
	playerData.Exp += Exp
	playerData.Gems += Gems
	TimescalePurchase.Publish(player)
	ModifierRewards.Record(playerData, modifierPolicy, isTriumph, info.Message.Value == "GAME OVER", difficulty)
	playerData.Pumpkins += BattlePass
	
	local plyrKills = player:FindFirstChild("Kills")
	
	playerData.Kills += plyrKills.Value

	
	------------------------------------------------
	-- SAVE
	------------------------------------------------
	local success, err
	local attempt = 1

	repeat
		success, err = pcall(function()
			local stored=database:UpdateAsync(player.UserId, function(oldData)
				return CrateProfile.MergeForSave(playerData,oldData)
			end)
			CrateProfile.Sync(playerData,stored)
		end)

		attempt += 1
		if not success then task.wait(1) end

	until success or attempt >= 3

	if not success then
		player:Kick("Data save failed")
	else
		EventWallet.MarkSaved(player, currencyVersion)
		TimescalePurchase.MarkSaved(player, timescaleVersion)
	end
end

GetMedalStatus.OnServerInvoke = function(player, mapName, difficulty)

	local playerData = data[player.UserId]

	if not playerData then
		return false
	end

	playerData.CompletedMaps =
		playerData.CompletedMaps or {}

	local mapData =
		playerData.CompletedMaps[mapName]

	if not mapData then
		return true
	end

	return mapData[difficulty] ~= true
end

------------------------------------------------
-- EXIT EVENT
------------------------------------------------
exitEvent.OnServerEvent:Connect(saveData)

------------------------------------------------
-- SERVER SHUTDOWN SAVE
------------------------------------------------
local function saveLoadedCurrency(player)
	local playerData = data[player.UserId]
	if not playerData or not (EventWallet.Dirty(player) or TimescalePurchase.Dirty(player)) then return true end
	local version = EventWallet.Version(player)
	local timescaleVersion = TimescalePurchase.Version(player)
	local success, err
	for attempt=1,3 do
		success, err = pcall(function()
			local stored=database:UpdateAsync(player.UserId, function(oldData) return CrateProfile.MergeForSave(playerData,oldData) end)
			CrateProfile.Sync(playerData,stored)
		end)
		if success then
			EventWallet.MarkSaved(player, version)
			TimescalePurchase.MarkSaved(player, timescaleVersion)
			return true
		end
		task.wait(1)
	end
	warn("Loaded profile save failed:", player.UserId, err)
	return false
end

-- Fixed-price purchase endpoint. Inputs never supply a price, balance or ownership.
local functions = ReplicatedStorage:WaitForChild("Functions")
local purchaseRemote = functions:FindFirstChild("PurchaseTimescale")
if not purchaseRemote then
	purchaseRemote = Instance.new("RemoteFunction")
	purchaseRemote.Name = "PurchaseTimescale"
	purchaseRemote.Parent = functions
end
local lastPurchaseRequest = {}
purchaseRemote.OnServerInvoke = function(player, action)
	if action ~= "Status" and action ~= "Purchase" then return nil end
	if action == "Status" then return TimescalePurchase.Publish(player) end
	local now = os.clock()
	if lastPurchaseRequest[player] and now - lastPurchaseRequest[player] < 0.5 then
		return {Success=false, Error="Please wait a moment before trying again."}
	end
	lastPurchaseRequest[player] = now
	local result = TimescalePurchase.Buy(player)
	if result.Success and result.Changed then
		-- Save the same loaded profile, without awarding match rewards.
		result.Saved = saveLoadedCurrency(player)
	end
	return result
end
Players.PlayerRemoving:Connect(function(player) lastPurchaseRequest[player] = nil end)

game:BindToClose(function()
	local deadline = os.clock() + 25
	local pendingSaves = 0
	if not RunService:IsStudio() then
		for _, player in pairs(Players:GetPlayers()) do
			pendingSaves += 1
			EventWallet.Close(player)
			TimescalePurchase.Close(player)
			task.spawn(function()
				local ok, err = pcall(saveData, player)
				if not ok then warn("Shutdown reward save failed:", player.UserId, err) end
				saveLoadedCurrency(player)
				pendingSaves -= 1
			end)
		end
	end
	MatchCrates:Flush(deadline)
	while (pendingSaves > 0 or disconnectSaves > 0) and os.clock() < deadline do task.wait(0.1) end
end)

ReplicatedStorage.Functions.GetData.OnServerInvoke = function(player) 
	return data[player.UserId]
end

------------------------------------------------
-- DATA ACCESS
------------------------------------------------
_G.DataStore = {
	GetPlayerData = function(player)
		return data[player.UserId]
	end,
	SavePlayerData = saveData
}

-- Currency pickups do not make datastore calls. Persist dirty loaded balances on
-- disconnect without running the match-reward calculation a second time.
Players.PlayerRemoving:Connect(function(player)
	MatchCrates:Removing(player)
	EventWallet.Close(player)
	TimescalePurchase.Close(player)
	if data[player.UserId] and (EventWallet.Dirty(player) or TimescalePurchase.Dirty(player)) then
		disconnectSaves += 1
		saveLoadedCurrency(player)
		disconnectSaves -= 1
	end
	loading[player]=nil
	player:SetAttribute('DataLoaded',false)
	EventWallet.Forget(player)
	TimescalePurchase.Forget(player)
	data[player.UserId] = nil
	rewardLock[player.UserId] = nil
end)
