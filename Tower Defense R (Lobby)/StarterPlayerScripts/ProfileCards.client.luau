local Players = game:GetService("Players")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local UserInputService = game:GetService("UserInputService")

------------------------------------------------
-- GUI
------------------------------------------------

local gui = player:WaitForChild("PlayerGui")
local GameGUI = gui:WaitForChild("MainGUI")
local ProfileCard = GameGUI:WaitForChild("PlayerProfileCard")

------------------------------------------------
-- REPLICATED STORAGE
------------------------------------------------

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GetPlayerProfile =
	ReplicatedStorage:WaitForChild("GetPlayerProfile")

local Maps =
	require(ReplicatedStorage:WaitForChild("MapIndex"))

local TowerShop =
	require(ReplicatedStorage:WaitForChild("TowerShop"))

local TowerIcons =
	require(ReplicatedStorage.GameModules:WaitForChild("TowerIcons"))

------------------------------------------------
-- VARIABLES
------------------------------------------------

ProfileCard.Visible = false

-- Player currently underneath mouse
local currentPlayer = nil

-- Player whose profile is open
local selectedPlayer = nil
local lastTowerDataKey = nil

-- Current local highlight
local currentHighlight = nil

------------------------------------------------
-- TOWER LAYOUT COLORS
------------------------------------------------

local layoutColors = {
	Starter = Color3.fromRGB(85, 255, 127),
	Intermediate = Color3.fromRGB(0, 170, 255),
	Advanced = Color3.fromRGB(255, 89, 89),
	Hardcore = Color3.fromRGB(85, 0, 255),
	Golden = Color3.fromRGB(255, 215, 0),
	Event = Color3.fromRGB(255, 0, 0),
	Default = Color3.fromRGB(57, 57, 57),
	Exclusive = Color3.fromRGB(255, 255, 255)
}

------------------------------------------------
-- FIND PLAYER FROM PART
------------------------------------------------

local function GetPlayerFromPart(part)

	if not part then
		return nil
	end

	local character =
		part:FindFirstAncestorOfClass("Model")

	if not character then
		return nil
	end

	return Players:GetPlayerFromCharacter(character)

end

------------------------------------------------
-- REMOVE HIGHLIGHT
------------------------------------------------

local function RemoveHighlight()

	if currentHighlight then
		currentHighlight:Destroy()
		currentHighlight = nil
	end

	currentPlayer = nil

end

------------------------------------------------
-- CREATE HIGHLIGHT
------------------------------------------------

local function HighlightPlayer(targetPlayer)

	if targetPlayer == player then
		return
	end

	if currentPlayer == targetPlayer then
		return
	end

	RemoveHighlight()

	local character = targetPlayer.Character

	if not character then
		return
	end

	local highlight = Instance.new("Highlight")

	highlight.Name = "LocalHoverHighlight"

	-- Only this client sees it
	highlight.Adornee = character

	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0

	highlight.Parent = character

	currentPlayer = targetPlayer
	currentHighlight = highlight

end

------------------------------------------------
-- MOUSE HOVER
------------------------------------------------

mouse.Move:Connect(function()

	local targetPlayer =
		GetPlayerFromPart(mouse.Target)

	if targetPlayer then
		HighlightPlayer(targetPlayer)
	else
		RemoveHighlight()
	end

end)

------------------------------------------------
-- PROFILE PICTURE
------------------------------------------------

local function LoadProfilePicture(
	targetPlayer,
	PlayerInfoArea
)

	local success, image = pcall(function()

		return Players:GetUserThumbnailAsync(
			targetPlayer.UserId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size420x420
		)

	end)

	if success then

		PlayerInfoArea.PlayerIcon.ImageLabel.Image =
			image

	else

		warn(
			"Failed to load profile picture for "
				.. targetPlayer.Name
		)

	end

end

------------------------------------------------
-- FIND SKIN FOR TOWER
------------------------------------------------

local function getSkinForTower(
	towerName,
	skinName
)

	if not towerName or not skinName then
		return nil
	end

	local towerIcons =
		TowerIcons[towerName]

	if towerIcons
		and towerIcons[skinName]
	then
		return skinName
	end

	return nil

end

------------------------------------------------
-- GET TOWER ICON
------------------------------------------------

local function getTowerIcon(
	towerName,
	skinName
)

	if not towerName then
		return nil
	end

	local towerIcons =
		TowerIcons[towerName]

	if not towerIcons then
		return nil
	end

	------------------------------------------------
	-- PREFER SKIN ICON
	------------------------------------------------

	if skinName
		and towerIcons[skinName]
	then

		return towerIcons[skinName].IconID

	end

	------------------------------------------------
	-- FALLBACK TO BASE TOWER
	------------------------------------------------

	if towerIcons[towerName] then

		return towerIcons[towerName].IconID

	end

	return nil

end

------------------------------------------------
-- UPDATE PROFILE TOWER SLOT
------------------------------------------------

local function updateProfileTower(
	slotIndex,
	towerName,
	skinName
)

	local PlayerInfoArea =
		ProfileCard:WaitForChild(
			"PlayerInfoArea"
		)

	local SelectedTowers =
		PlayerInfoArea:WaitForChild(
			"SelectedTowers"
		)

	local slot =
		SelectedTowers:FindFirstChild(
			"Slot" .. slotIndex
		)

	if not slot then
		return
	end

	local Button =
		slot:FindFirstChild("Button")

	if not Button then
		return
	end

	local Pattern =
		Button:FindFirstChild("Pattern")

	if not Pattern then
		return
	end

	local UIStroke =
		Button:FindFirstChild("UIStroke")

	local Price =
		slot:FindFirstChild("Price")

	------------------------------------------------
	-- RESET IMAGE
	------------------------------------------------

	-- Always clear the previous icon first.
	-- This also handles slots that become empty.
	Pattern.Image = ""

	------------------------------------------------
	-- RESET PRICE
	------------------------------------------------

	if Price then
		Price.Text = "$0"
	end

	------------------------------------------------
	-- RESET STROKE
	------------------------------------------------

	if UIStroke then

		UIStroke.Color =
			layoutColors.Default

		if UIStroke:FindFirstChild(
			"Default"
			) then

			UIStroke.Default.Enabled = true

		end

		if UIStroke:FindFirstChild(
			"Excusive"
			) then

			UIStroke.Excusive.Enabled = false

		end

	end

	------------------------------------------------
	-- EMPTY SLOT
	------------------------------------------------

	if not towerName
		or towerName == ""
	then

		return

	end

	------------------------------------------------
	-- GET ICON
	------------------------------------------------

	local iconID =
		getTowerIcon(
			towerName,
			skinName
		)

	if iconID then

		Pattern.Image =
			"rbxassetid://" .. tostring(iconID)

	end

	------------------------------------------------
	-- TOWER DATA
	------------------------------------------------

	local towerData =
		TowerShop[towerName]

	if not towerData then
		return
	end

	------------------------------------------------
	-- PRICE
	------------------------------------------------

	if Price
		and towerData.PlacementCost
	then

		Price.Text =
			"$" .. tostring(
				towerData.PlacementCost
			)

	end

	------------------------------------------------
	-- LAYOUT COLOR
	------------------------------------------------

	local layoutCategory =
		towerData.ShopLayout

	if UIStroke then

		local color =
			layoutColors[
		layoutCategory
		]
			or layoutColors.Default

		UIStroke.Color = color

		------------------------------------------------
		-- EXCLUSIVE EFFECT
		------------------------------------------------

		if layoutCategory == "Exclusive" then

			if UIStroke:FindFirstChild(
				"Default"
				) then

				UIStroke.Default.Enabled = false

			end

			if UIStroke:FindFirstChild(
				"Excusive"
				) then

				UIStroke.Excusive.Enabled = true

			end

		else

			if UIStroke:FindFirstChild(
				"Default"
				) then

				UIStroke.Default.Enabled = true

			end

			if UIStroke:FindFirstChild(
				"Excusive"
				) then

				UIStroke.Excusive.Enabled = false

			end

		end

	end

end

------------------------------------------------
-- UPDATE ALL PROFILE TOWERS
------------------------------------------------

local function UpdatePlayerTowers(PlayerData)

	local SelectedTowers =
		PlayerData.SelectedTowers or {}

	local SelectedSkins =
		PlayerData.SelectedSkins or {}

	------------------------------------------------
	-- SIX SLOTS
	------------------------------------------------

	for slotIndex = 1, 6 do

		local towerName =
			SelectedTowers[slotIndex]

		local skinName = nil

		------------------------------------------------
		-- FIND SKIN BELONGING TO THIS TOWER
		------------------------------------------------

		if towerName then

			for _, skin in ipairs(
				SelectedSkins
				) do

				local validSkin =
					getSkinForTower(
						towerName,
						skin
					)

				if validSkin then

					skinName =
						validSkin

					break

				end

			end

		end

		print(
			"Profile Slot",
			slotIndex,
			"Tower:",
			towerName,
			"Skin:",
			skinName
		)

		------------------------------------------------
		-- UPDATE SLOT
		------------------------------------------------

		updateProfileTower(
			slotIndex,
			towerName,
			skinName
		)

	end

end

------------------------------------------------
-- AUTOMATIC PROFILE TOWER UPDATER
------------------------------------------------

local function GetTowerDataKey(PlayerData)

	local Towers =
		PlayerData.SelectedTowers or {}

	local Skins =
		PlayerData.SelectedSkins or {}

	local skinEntries = {}
	for key, value in Skins do
		table.insert(skinEntries, tostring(key) .. "=" .. tostring(value))
	end
	table.sort(skinEntries)
	return table.concat(Towers, "|") .. "||" .. table.concat(skinEntries, "|")

end

task.spawn(function()

	while true do

		task.wait(1)

		------------------------------------------------
		-- ONLY RUN WHILE A PROFILE IS OPEN
		------------------------------------------------

		if ProfileCard.Visible
			and selectedPlayer
		then

			local success, PlayerData =
				pcall(function()

					return GetPlayerProfile:InvokeServer(
						if type(selectedPlayer)=="table" then selectedPlayer.UserId else selectedPlayer
					)

				end)

			if success and PlayerData then

				local newTowerDataKey =
					GetTowerDataKey(
						PlayerData
					)

				------------------------------------------------
				-- ONLY UPDATE IF TOWERS/SKINS CHANGED
				------------------------------------------------

				if newTowerDataKey
					~= lastTowerDataKey
				then

					lastTowerDataKey =
						newTowerDataKey

					UpdatePlayerTowers(
						PlayerData
					)

				end

			end

		else

			------------------------------------------------
			-- RESET WHEN PROFILE CLOSES
			------------------------------------------------

			lastTowerDataKey = nil

		end

	end

end)

------------------------------------------------
-- UPDATE PLAYER MAP INDEX
------------------------------------------------

local function UpdatePlayerMapIndex(
	PlayerData
)

	local PlayerMapIndex =
		ProfileCard:WaitForChild(
			"PlayerMapIndex"
		)

	local ScrollingFrame =
		PlayerMapIndex:WaitForChild(
			"ScrollingFrame"
		)

	local Template =
		ScrollingFrame:WaitForChild(
			"Template"
		)

	local CompletedMaps =
		PlayerData.CompletedMaps or {}

	local HighestWaves =
		PlayerData.HighestWaves or {}

	------------------------------------------------
	-- TITLE
	------------------------------------------------

	PlayerMapIndex.TextLabel.Text =
		PlayerData.Username .. "'s Index"

	------------------------------------------------
	-- COMPLETION
	------------------------------------------------

	local TotalCompletions = 0
	local CompletedCount = 0

	------------------------------------------------
	-- EXISTING MAPS
	------------------------------------------------

	local ExistingMaps = {}

	for _, MapFrame in ipairs(
		ScrollingFrame:GetChildren()
		) do

		if MapFrame:IsA("GuiObject")
			and MapFrame ~= Template
		then

			ExistingMaps[
			MapFrame.Name
			] = true

		end

	end

	------------------------------------------------
	-- MAPS
	------------------------------------------------

	for Order, MapName in ipairs(
		Maps.MapNames
		) do

		local MapInfo =
			Maps.Maps[MapName]

		if MapInfo then

			local MapFrame

			------------------------------------------------
			-- GET / CREATE
			------------------------------------------------

			if ExistingMaps[MapName] then

				MapFrame =
					ScrollingFrame:FindFirstChild(
						MapName
					)

			else

				MapFrame =
					Template:Clone()

				MapFrame.Name =
					MapName

				MapFrame.Visible = true

				MapFrame.Parent =
					ScrollingFrame

			end

			------------------------------------------------
			-- ORDER
			------------------------------------------------

			MapFrame.LayoutOrder =
				Order

			------------------------------------------------
			-- NAME
			------------------------------------------------

			MapFrame.MapName.Text =
				MapName
				.. " - "
				.. MapInfo.Difficulty

			------------------------------------------------
			-- IMAGE
			------------------------------------------------

			local MapImage =
				MapFrame:FindFirstChild(
					"MapIcon",
					true
				)

			if MapImage
				and MapImage:IsA("Frame")
			then

				local ImageLabel =
					MapImage:FindFirstChild(
						"ImageLabel"
					)

				if ImageLabel then

					ImageLabel.Image =
						MapInfo.Image

				end

			end

			------------------------------------------------
			-- BEST WAVE
			------------------------------------------------

			local HighestWave =
				MapFrame:FindFirstChild(
					"BestWave"
				)

			if HighestWave
				and HighestWave:IsA("TextLabel")
			then

				HighestWave.Text =
					"Best Wave: "
					.. tostring(
						HighestWaves[
						MapName
						] or 0
					)

			end

			------------------------------------------------
			-- MEDALS
			------------------------------------------------

			local Medals =
				MapFrame:FindFirstChild(
					"Medals"
				)

			if Medals then

				local MapCompletions =
					CompletedMaps[
				MapName
				] or {}

				local Modes = {
					"Easy",
					"Normal",
					"Hard",
				}

				for _, Mode in ipairs(
					Modes
					) do

					local Medal =
						Medals:FindFirstChild(
							Mode
						)

					if Medal
						and (
							Medal:IsA(
								"ImageLabel"
							)
								or Medal:IsA(
									"ImageButton"
								)
						)
					then

						TotalCompletions += 1

						if MapCompletions[
							Mode
							] == true
						then

							CompletedCount += 1

							Medal.ImageColor3 =
								Color3.fromRGB(
									255,
									255,
									255
								)

						else

							Medal.ImageColor3 =
								Color3.fromRGB(
									0,
									0,
									0
								)

						end

					end

				end

			end

		end

	end

	------------------------------------------------
	-- COMPLETION PERCENTAGE
	------------------------------------------------

	local CompletionPercentage = 0

	if TotalCompletions > 0 then

		CompletionPercentage =
			(
				CompletedCount
				/ TotalCompletions
			) * 100

	end

	------------------------------------------------
	-- COMPLETION LABEL
	------------------------------------------------

	local CompletedLabel =
		PlayerMapIndex:FindFirstChild(
			"Completed",
			true
		)

	if CompletedLabel
		and CompletedLabel:IsA("TextLabel")
	then

		CompletedLabel.Text =
			string.format(
				"%.1f%% Complete",
				CompletionPercentage
			)

	end

end

------------------------------------------------
-- OPEN PLAYER PROFILE
------------------------------------------------

local function OpenPlayerProfile(
	targetPlayer
)

	if not targetPlayer then
		return
	end

	-- Don't open your own profile
	if targetPlayer == player then
		return
	end

	------------------------------------------------
	-- SELECT PLAYER
	------------------------------------------------

	selectedPlayer =
		targetPlayer

	lastTowerDataKey = nil

	------------------------------------------------
	-- SHOW PROFILE
	------------------------------------------------

	ProfileCard.Visible = true

	ProfileCard.PlayerMapIndex.Visible =
		false

	ProfileCard:SetAttribute(
		"PlayerUserId",
		selectedPlayer.UserId
	)

	------------------------------------------------
	-- GET DATA
	------------------------------------------------

	local PlayerData

	local success, result =
		pcall(function()

			return GetPlayerProfile:InvokeServer(
				if type(selectedPlayer)=="table" then selectedPlayer.UserId else selectedPlayer
			)

		end)

	if not success then
		selectedPlayer = nil
		ProfileCard.Visible = false
		warn(
			"Failed to get player profile:",
			result
		)

		return

	end

	PlayerData = result

	if not PlayerData then
		selectedPlayer = nil
		ProfileCard.Visible = false
		warn(
			"Failed to get player profile"
		)

		return

	end

	------------------------------------------------
	-- PLAYER INFO
	------------------------------------------------

	local PlayerInfoArea =
		ProfileCard:WaitForChild(
			"PlayerInfoArea"
		)

	PlayerInfoArea.PlayerName.Text =
		PlayerData.Username
		.. "'s Profile"

	PlayerInfoArea.Wins.Text =
		"Wins: "
		.. tostring(
			PlayerData.Wins
		)

	PlayerInfoArea.LevelCount.Text =
		"Lvl. "
		.. tostring(
			PlayerData.Level
		)

	------------------------------------------------
	-- MODE WINS
	------------------------------------------------

	local WinsArea =
		PlayerInfoArea:WaitForChild(
			"WinsArea"
		)

	WinsArea.EasyWins.Amount.Text =
		tostring(
			PlayerData.EasyWins
		)

	WinsArea.NormalWins.Amount.Text =
		tostring(
			PlayerData.NormalWins
		)

	WinsArea.HardWins.Amount.Text =
		tostring(
			PlayerData.HardWins
		)

	------------------------------------------------
	-- PROFILE PICTURE
	------------------------------------------------

	LoadProfilePicture(
		selectedPlayer,
		PlayerInfoArea
	)

	------------------------------------------------
	-- TOWERS
	------------------------------------------------

	UpdatePlayerTowers(
		PlayerData
	)

	------------------------------------------------
	-- MAP INDEX
	------------------------------------------------

	UpdatePlayerMapIndex(
		PlayerData
	)

end

------------------------------------------------
-- PC CLICK
------------------------------------------------

mouse.Button1Down:Connect(function()

	if not currentPlayer then
		return
	end

	OpenPlayerProfile(
		currentPlayer
	)

end)

------------------------------------------------
-- MOBILE PLAYER TAP
------------------------------------------------

UserInputService.TouchTap:Connect(function(
	touchPositions,
	gameProcessed
)

	-- Don't interact with players if the tap
	-- was already handled by another UI element
	if gameProcessed then
		return
	end

	local touchPosition =
		touchPositions[1]

	if not touchPosition then
		return
	end

	------------------------------------------------
	-- RAYCAST FROM CAMERA
	------------------------------------------------

	local camera =
		workspace.CurrentCamera

	if not camera then
		return
	end

	local ray =
		camera:ViewportPointToRay(
			touchPosition.X,
			touchPosition.Y
		)

	local raycastParams =
		RaycastParams.new()

	raycastParams.FilterType =
		Enum.RaycastFilterType.Exclude

	raycastParams.FilterDescendantsInstances = {
		player.Character
	}

	local result =
		workspace:Raycast(
			ray.Origin,
			ray.Direction * 1000,
			raycastParams
		)

	if not result then
		return
	end

	------------------------------------------------
	-- FIND PLAYER
	------------------------------------------------

	local targetPlayer =
		GetPlayerFromPart(
			result.Instance
		)

	if not targetPlayer then
		return
	end

	------------------------------------------------
	-- OPEN PROFILE
	------------------------------------------------

	OpenPlayerProfile(
		targetPlayer
	)

end)

------------------------------------------------
-- CLOSE PROFILE CARD
------------------------------------------------

local PlayerInfoArea =
	ProfileCard:WaitForChild(
		"PlayerInfoArea"
	)

local CloseButton =
	PlayerInfoArea.CloseArea:WaitForChild(
		"Button"
	)

CloseButton.Activated:Connect(function()

	ProfileCard.Visible = false

	ProfileCard.PlayerMapIndex.Visible =
		false

	selectedPlayer = nil

	lastTowerDataKey = nil

end)

------------------------------------------------
-- OPEN / CLOSE MAP INDEX
------------------------------------------------

local OpenMapIndexButton =
	PlayerInfoArea.OpenMapIndex:WaitForChild(
		"Button"
	)

OpenMapIndexButton.Activated:Connect(function()

	if not selectedPlayer then
		return
	end

	ProfileCard.PlayerMapIndex.Visible =
		not ProfileCard.PlayerMapIndex.Visible

end)
-- Same profile card for party members, including members in another Lobby server.
local partyProfile=GameGUI:FindFirstChild("OpenMatchmakingProfile") or Instance.new("BindableEvent")
partyProfile.Name="OpenMatchmakingProfile";partyProfile.Parent=GameGUI
partyProfile.Event:Connect(function(member)
 if type(member)=="table" and type(member.UserId)=="number" then OpenPlayerProfile(member) end
end)
