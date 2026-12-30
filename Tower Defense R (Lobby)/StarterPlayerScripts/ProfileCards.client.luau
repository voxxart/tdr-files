local Players = game:GetService("Players")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local UserInputService = game:GetService("UserInputService")

------------------------------------------------
-- GUI
------------------------------------------------

local gui = player:WaitForChild("PlayerGui")
local GameGUI = gui:WaitForChild("MainGUI")
local ProfileWindow=GameGUI:FindFirstChild("ProfileCard") or GameGUI:FindFirstChild("PlayerProfileCard")
while not ProfileWindow do
 local added=GameGUI.ChildAdded:Wait()
 if added.Name=="ProfileCard" or added.Name=="PlayerProfileCard" then ProfileWindow=added end
end
local ProfileCard=ProfileWindow:FindFirstChild("ProfileCard") or ProfileWindow
local PlayerInfoArea=ProfileCard:WaitForChild("PlayerInfoArea")
local statArea=PlayerInfoArea:WaitForChild("DetailedStats"):WaitForChild("InviteArea")
local statLabels={}
for _,name in {"Wins","Loses","EasyWins","NormalWins","HardWins"} do
 statLabels[name]=statArea:WaitForChild(name):WaitForChild("Label")
end
local avatarIcon=PlayerInfoArea:WaitForChild("PlayerIcon"):WaitForChild("Icon")
local levelLabel=PlayerInfoArea:WaitForChild("Level")
local profileRequest=0
local alive=true
local connections={}
local function connect(signal,callback)
 local connection=signal:Connect(callback);table.insert(connections,connection);return connection
end
local function visible(value)
 if ProfileCard~=ProfileWindow then ProfileCard.Visible=value end
 ProfileWindow.Visible=value
end
visible(false)

------------------------------------------------
-- REPLICATED STORAGE
------------------------------------------------

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GetPlayerProfile =
	ReplicatedStorage:WaitForChild("GetPlayerProfile")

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
	local ancestor = part
	while ancestor and ancestor ~= workspace do
		if ancestor:IsA("Model") then
			local targetPlayer = Players:GetPlayerFromCharacter(ancestor)
			if targetPlayer then return targetPlayer end
		end
		ancestor = ancestor.Parent
	end
	return nil
end

-- Mouse.Target automatically ignores the local character. Use an explicit ray
-- for both input paths so a player's own body/accessories can be selected too.
local profileRaycastParams = RaycastParams.new()
profileRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
local profileCamera
local function GetPlayerAtScreenPosition(position)
	local camera = workspace.CurrentCamera
	if not camera or not position then return nil end
	if profileCamera ~= camera then
		profileCamera = camera
		profileRaycastParams.FilterDescendantsInstances = {camera}
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, profileRaycastParams)
	return result and GetPlayerFromPart(result.Instance) or nil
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

	local character = targetPlayer.Character
	if currentPlayer == targetPlayer and currentHighlight and currentHighlight.Parent==character then
		return
	end

	RemoveHighlight()

	if not character then
		return
	end

	local highlight = Instance.new("Highlight")

	highlight.Name = "LocalHoverHighlight"

	-- Only this client sees it
	highlight.Adornee = character

	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0
	if targetPlayer==player then highlight.OutlineColor=Color3.fromRGB(70,70,70) end

	highlight.Parent = character

	currentPlayer = targetPlayer
	currentHighlight = highlight

end

------------------------------------------------
-- MOUSE HOVER
------------------------------------------------

connect(mouse.Move,function()

	local targetPlayer =
		GetPlayerAtScreenPosition(UserInputService:GetMouseLocation())

	if targetPlayer then
		HighlightPlayer(targetPlayer)
	else
		RemoveHighlight()
	end

end)

------------------------------------------------
-- PROFILE PICTURE
------------------------------------------------

local function UpdatePlayerStats(PlayerData)
 local username=PlayerData.Username or "Player"
 local displayName=PlayerData.DisplayName
 PlayerInfoArea.PlayerName.Text=if type(displayName)=="string" and displayName~="" and displayName~=username
  then displayName.." (@"..username..")" else username
 levelLabel.Text="Lvl. "..tostring(PlayerData.Level or 0)
 for name,label in statLabels do
  local value=PlayerData[name]
  if name=="Loses" and value==nil then value=PlayerData.Losses end
  label.Text=tostring(value or 0)
 end
end

local function LoadProfilePicture(targetPlayer,request)
 if not alive or request~=profileRequest or selectedPlayer~=targetPlayer or not ProfileWindow.Visible then return end
 avatarIcon.Image="rbxthumb://type=AvatarHeadShot&id="..tostring(targetPlayer.UserId).."&w=420&h=420"
 local success,image=pcall(Players.GetUserThumbnailAsync,Players,targetPlayer.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size420x420)
 if success and alive and request==profileRequest and selectedPlayer==targetPlayer and ProfileWindow.Visible then avatarIcon.Image=image end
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

	while alive do

		task.wait(1)

		------------------------------------------------
		-- ONLY RUN WHILE A PROFILE IS OPEN
		------------------------------------------------

		if ProfileWindow.Visible
			and selectedPlayer
		then

			local target=selectedPlayer
			local request=profileRequest
			local success, PlayerData =
				pcall(function()

					return GetPlayerProfile:InvokeServer(
						if type(target)=="table" then target.UserId else target
					)

				end)

			if success and PlayerData and alive and request==profileRequest and selectedPlayer==target and ProfileWindow.Visible then
				UpdatePlayerStats(PlayerData)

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
-- OPEN PLAYER PROFILE
------------------------------------------------

local function CloseProfile()
 profileRequest+=1;selectedPlayer=nil;lastTowerDataKey=nil
 ProfileWindow:SetAttribute("PlayerUserId",nil)
 visible(false)
end

local function OpenPlayerProfile(targetPlayer)
 if not targetPlayer or not alive then return end
 profileRequest+=1
 local request=profileRequest
 selectedPlayer=targetPlayer;lastTowerDataKey=nil
 ProfileWindow:SetAttribute("PlayerUserId",targetPlayer.UserId)
 visible(true)
 local success,data=pcall(GetPlayerProfile.InvokeServer,GetPlayerProfile,
  if type(targetPlayer)=="table" then targetPlayer.UserId else targetPlayer)
 if not alive or request~=profileRequest or selectedPlayer~=targetPlayer or not ProfileWindow.Visible then return end
 if not success or not data then CloseProfile();warn("Failed to get player profile",data);return end
 UpdatePlayerStats(data)
 UpdatePlayerTowers(data)
 lastTowerDataKey=GetTowerDataKey(data)
 task.spawn(LoadProfilePicture,targetPlayer,request)
end

------------------------------------------------
-- PC CLICK
------------------------------------------------

connect(UserInputService.InputBegan,function(input, gameProcessed)
	if gameProcessed or input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local targetPlayer = GetPlayerAtScreenPosition(UserInputService:GetMouseLocation())
	if targetPlayer then OpenPlayerProfile(targetPlayer) end
end)

------------------------------------------------
-- MOBILE PLAYER TAP
------------------------------------------------

connect(UserInputService.TouchTap,function(touchPositions, gameProcessed)
	if gameProcessed then return end
	local targetPlayer = GetPlayerAtScreenPosition(touchPositions[1])
	if targetPlayer then OpenPlayerProfile(targetPlayer) end
end)

------------------------------------------------
-- CLOSE PROFILE CARD
------------------------------------------------
local CloseButton=ProfileCard:WaitForChild("Close")
if not CloseButton:IsA("GuiButton") then CloseButton=CloseButton:WaitForChild("Button") end
connect(CloseButton.Activated,CloseProfile)
connect(ProfileWindow:GetPropertyChangedSignal("Visible"),function()
 if not ProfileWindow.Visible and selectedPlayer then CloseProfile() end
end)

-- Same profile card for party members, including members in another Lobby server.
local partyProfile=GameGUI:FindFirstChild("OpenMatchmakingProfile") or Instance.new("BindableEvent")
partyProfile.Name="OpenMatchmakingProfile";partyProfile.Parent=GameGUI
connect(partyProfile.Event,function(member)
 if type(member)=="table" and type(member.UserId)=="number" then OpenPlayerProfile(member) end
end)

script.Destroying:Connect(function()
 alive=false;CloseProfile();RemoveHighlight()
 for _,connection in connections do connection:Disconnect() end
 table.clear(connections)
end)
