-- ============================================================
--  ShopClient.lua  |  LocalScript
--  Tower & Skin shop UI — optimised
--
--  Fixes vs prior version:
--    • Tower grid button icons refresh when a skin is equipped/unequipped
--    • SkinName labels are stored per-panel (not on the shared Template node)
--    • _purchaseState keys namespaced to avoid tower/skin name collisions
--    • LoadSkins early-return now still hides stale detail panels
--    • setPurchaseTextFor / setPurchaseTextForSkin only touch the right panel type
--    • refreshViewportForTower() updates the grid icon and open detail preview
-- ============================================================

local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local Players            = game:GetService("Players")
local MarketPlaceService = game:GetService("MarketplaceService")
local BadgeService       = game:GetService("BadgeService")
local TweenService       = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local towers        = require(ReplicatedStorage:WaitForChild("TowerShop"))
local SkinModule    = require(ReplicatedStorage:WaitForChild("SkinShop"))
local TowerIcons    = require(ReplicatedStorage.GameModules:WaitForChild("TowerIcons"))
local ReaperContract = require(ReplicatedStorage.GameModules:WaitForChild("ReaperContract"))
local NametagModule = require(ReplicatedStorage.GameModules:WaitForChild("Nametags"))
local TowerRepo     = ReplicatedStorage:WaitForChild("TowerViewport")

local getDataFunc      = ReplicatedStorage:WaitForChild("GetData")
local interactItemFunc = ReplicatedStorage:WaitForChild("InteractItem")
local updateUI         = ReplicatedStorage.Events:WaitForChild("UpdateDataUI")
local NametagEvent     = ReplicatedStorage.Events:WaitForChild("Nametag")
local NametagResult    = ReplicatedStorage.Events:WaitForChild("NametagResult")

local player = Players.LocalPlayer
local gui    = script.Parent

-- UI references (hoisted once)
local money            = gui.Info.Coins
local itemsFrame       = gui.Shop.Towers.TowerArea.ScrollingFrame
local SkinitemsFrame   = gui.Shop.Towers.SkinArea.ScrollingFrame
local itemFrameShop    = gui.Shop
local InventoryUI      = gui.Shop:WaitForChild("Inventory")
local Buttons          = gui.Shop.Buttons
local ShopTemplate     = itemFrameShop.Towers.Template        -- detail panel template
local TowerTemplate    = itemsFrame.Template           -- tower grid button template
local SkinBtnTemplate  = SkinitemsFrame.Template       -- skin grid button template
-- Tower cards use Icon; remove the legacy preview before cloning the template.
local oldTowerPreview = TowerTemplate:FindFirstChild("ViewportFrame")
if oldTowerPreview then oldTowerPreview:Destroy() end
local ShopSkinArea     = gui.Shop.Towers.SkinArea
local ShopTowerArea    = gui.Shop.Towers.TowerArea
local ShopTemplateBtns = gui.Shop.Towers.Template.Buy.Buttons

-- Nametag shop refs -- exact hierarchy from the supplied template
local NametagUI       = itemFrameShop.Nametags
local NametagScroll   = NametagUI.GeneralArea.ScrollingFrame
local NametagTemplate = NametagScroll:WaitForChild("Template")

-- Badge / Gamepass IDs
local SergeantGamepassId     = 1333397449
local HeliGamepassId         = 1509312916
local MortarGamepassId       = 1509700806
local OutlawBadgeId          = 3384167215995522
local AprilBadgeId           = 2904237020061756
local UndeadBadgeId          = 3155157923013518

-- ============================================================
--  Player data defaults
-- ============================================================
local playerData = {
	Coins=150, Gems=0, Shards=0, Level=0, Wins=0, PVPWins=0,
	Exp=0, EventCurrency=0, BattlePassLevel=0,
	RequiredBattlePassExp=0, RequiredExp=0,
	SelectedTowers={"Trooper"},
	SelectedMoonEventTowers={"Golden Juggernaut","Golden Shotgunner","Marksman","General","DJ"},
	OwnedTowers={"Trooper"},
	OwnedSkins={}, SelectedSkins={}, SkinsHave={},
	UsedCodes={}, OwnedQuests={}, ClaimableQuests={},
	OwnedTagFlairs={"Default"},
	EquippedFlairs="Default",
}

-- ============================================================
--  Session caches
-- ============================================================
local _badgeCache    = {}
local _gamepassCache = {}
local _awardedThisSession = {}

-- Nametag cards are built once and only refreshed after that.
local _nametagCards = {}       -- [tagKey] = card state
local _nametagBuilt = false
local _ownedTagSet = {}
local _nametagBusy = false

-- Built tower buttons (name → button instance) — persists across shop opens
local _towerButtons = {}

-- Built detail panels.
--   Keys are namespaced: "tower:Name" or "skin:Name"
local _detailPanels = {}

-- Skin buttons per tower (towerName → {skinName → button})
local _skinButtons = {}

-- Currently visible detail panel key ("tower:X" or "skin:X")
local activePanelKey = nil
-- Which tower's skins are currently shown
local activeSkinsTower = nil
-- Which tower currently has its skin grid open (so stroke resets on re-show)
local skinGridOpenForTower = nil

local shopVisible = false

-- ============================================================
--  Helpers
-- ============================================================

local function Comma(n)
	local s = tostring(n)
	while true do
		local result, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = result
		if k == 0 then break end
	end
	return s
end

local function hasBadge(badgeId)
	if _badgeCache[badgeId] ~= nil then return _badgeCache[badgeId] end
	local ok, result = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badgeId)
	_badgeCache[badgeId] = ok and result or false
	return _badgeCache[badgeId]
end

local function hasGamepass(passId)
	if _gamepassCache[passId] ~= nil then return _gamepassCache[passId] end
	local ok, result = pcall(MarketPlaceService.UserOwnsGamePassAsync, MarketPlaceService, player.UserId, passId)
	_gamepassCache[passId] = ok and result or false
	return _gamepassCache[passId]
end

local function ownsTower(name)    return table.find(playerData.OwnedTowers,   name) ~= nil end
local function isTowerSelected(n) return table.find(playerData.SelectedTowers, n)   ~= nil end
local function ownsSkin(name)     return table.find(playerData.OwnedSkins,     name) ~= nil end
local function isSkinSelected(n)  return table.find(playerData.SelectedSkins,  n)   ~= nil end

-- A crate can unlock an off-sale skin after this tower's grid was cached.
local function skinGridComplete(towerName, buttons)
	for _,skin in pairs(SkinModule[towerName] or {}) do
		if (skin.OnSale or ownsSkin(skin.SkinName)) and not buttons[skin.SkinName] then return false end
	end
	return true
end

-- Tower grid equipped indicator. Only changes gradient properties when needed.
-- The UIStroke is a direct child of each tower grid button.
local function refreshTowerEquippedStroke(towerName)
	local btn = _towerButtons[towerName]
	if not btn then return end

	local stroke = btn:FindFirstChild("UIStroke")
	if not stroke then return end

	local defaultGradient = stroke:FindFirstChild("Default")
	local equippedGradient = stroke:FindFirstChild("Equipped")
	local equipped = isTowerSelected(towerName)

	if defaultGradient and defaultGradient:IsA("UIGradient") then
		if defaultGradient.Enabled ~= (not equipped) then
			defaultGradient.Enabled = not equipped
		end
	end
	if equippedGradient and equippedGradient:IsA("UIGradient") then
		if equippedGradient.Enabled ~= equipped then
			equippedGradient.Enabled = equipped
		end
	end
end

local function refreshAllTowerEquippedStrokes()
	for towerName in pairs(_towerButtons) do
		refreshTowerEquippedStroke(towerName)
	end
end

local function removeFromArray(t, value)
	local i = table.find(t, value)
	if i then table.remove(t, i) end
end

local function playClick()
	local s = gui:FindFirstChild("Sounds")
	if s and s:FindFirstChild("Click") then s.Click:Play() end
end

-- ============================================================
--  Top bar refresh
-- ============================================================

local function refreshTopBars()
	money.Label.Text            = Comma(playerData.Coins)
	gui.Info.Gems.Label.Text    = Comma(playerData.Gems)
	gui.Info.PVPWins.Label.Text = Comma(playerData.PVPWins)
	gui.Settings.EventCurrency.Amount.Text    = Comma(playerData.CandyCanes)
end

-- ============================================================
--  Skins button stroke state helper
--  Pass the panel whose button strokes should be updated.
--  isOpen=true  → Close stroke (skin grid is open)
--  isOpen=false → Open stroke  (skin grid is closed)
-- ============================================================

local function setSkinsBtnState(panel, isOpen)
	local skinsBtn = panel and panel.Buy.Buttons.Skins
	if not skinsBtn then return end
	skinsBtn.UIStroke.Close.Enabled = isOpen
	skinsBtn.UIStroke.Open.Enabled  = not isOpen
end

-- ============================================================
--  Status helpers
-- ============================================================

local function getItemStatus(name)
	if isTowerSelected(name) then return "Equip"
	elseif ownsTower(name)   then return "Owned"
	else                          return "Sale"
	end
end

local function getSkinStatus(name)
	if isSkinSelected(name) then return "Equip"
	elseif ownsSkin(name)   then return "Owned"
	else                         return "Sale"
	end
end


-- ============================================================
--  NAMETAG SHOP
--  Uses the exact supplied template:
--
--  Template
--  ├─ Buttons
--  │  └─ Interact
--  │     ├─ UIStroke
--  │     ├─ Button
--  │     ├─ Coin
--  │     ├─ Equip
--  │     ├─ Equipped
--  │     ├─ Gem
--  │     ├─ Quest
--  │     ├─ Locked
--  │     └─ Value
--  ├─ Icon
--  ├─ Line
--  ├─ Description
--  └─ TagName
-- ============================================================

local PURCHASE_ALIASES = {
	coin = "Coins",
	coins = "Coins",
	gem = "Gems",
	gems = "Gems",
	quest = "Quest",
	badge = "Badge",
	exclusive = "Exclusive",
}

local function normalizePurchaseType(value)
	local raw = tostring(value or "Coins")
	return PURCHASE_ALIASES[string.lower(raw)] or raw
end

local function normalizeNametagData()
	if typeof(playerData.OwnedTagFlairs) ~= "table" then
		playerData.OwnedTagFlairs = {"Default"}
	end

	if not table.find(playerData.OwnedTagFlairs, "Default") then
		table.insert(playerData.OwnedTagFlairs, "Default")
	end

	if typeof(playerData.EquippedFlairs) ~= "string"
		or playerData.EquippedFlairs == ""
	then
		playerData.EquippedFlairs = "Default"
	end

	table.clear(_ownedTagSet)

	for _, tag in ipairs(playerData.OwnedTagFlairs) do
		_ownedTagSet[tag] = true
	end

	_ownedTagSet.Default = true
end

local function ownsNametag(tagKey)
	return _ownedTagSet[tagKey] == true
end

local function isNametagEquipped(tagKey)
	return playerData.EquippedFlairs == tagKey
end

local function findFirstImage(root)
	if not root then return nil end
	if root:IsA("ImageLabel") or root:IsA("ImageButton") then
		return root
	end
	return root:FindFirstChildWhichIsA("ImageLabel", true)
		or root:FindFirstChildWhichIsA("ImageButton", true)
end

local function setImageAsset(iconRoot, imageId)
	if not iconRoot then return end
	local image = findFirstImage(iconRoot)
	if not image then return end

	imageId = tostring(imageId or "")
	if imageId == "" then
		return
	end

	if not string.find(imageId, "rbxassetid://", 1, true) then
		imageId = "rbxassetid://" .. imageId
	end

	image.Image = imageId
end

local function getNametagRefs(card)
	local buttons = card:WaitForChild("Buttons")
	local interact = buttons:WaitForChild("Interact")

	local refs = {
		Card = card,
		Interact = interact,
		Button = interact:WaitForChild("Button"),
		Stroke = interact:FindFirstChild("UIStroke"),
		Value = interact:WaitForChild("Value"),

		Coin = interact:FindFirstChild("Coin"),
		Equip = interact:FindFirstChild("Equip"),
		Equipped = interact:FindFirstChild("Equipped"),
		Gem = interact:FindFirstChild("Gem"),
		Quest = interact:FindFirstChild("Quest"),
		Locked = interact:FindFirstChild("Locked"),

		TagName = card:WaitForChild("TagName"),
		Description = card:WaitForChild("Description"),
		Icon = card:FindFirstChild("Icon"),
	}

	local scale = card:FindFirstChild("ShopHoverScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "ShopHoverScale"
		scale.Scale = 1
		scale.Parent = card
	end

	refs.Scale = scale
	return refs
end

local function tweenNametagScale(state, target, duration, easingStyle)
	local refs = state.refs
	if not refs or not refs.Scale then return end

	if state.scaleTween then
		state.scaleTween:Cancel()
	end

	state.scaleTween = TweenService:Create(
		refs.Scale,
		TweenInfo.new(
			duration or 0.12,
			easingStyle or Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		),
		{Scale = target}
	)

	state.scaleTween:Play()
end

local function setOnlyStateImage(refs, imageName)
	local images = {
		Coin = refs.Coin,
		Equip = refs.Equip,
		Equipped = refs.Equipped,
		Gem = refs.Gem,
		Quest = refs.Quest,
		Locked = refs.Locked,
	}

	for name, image in pairs(images) do
		if image and image:IsA("GuiObject") then
			image.Visible = (name == imageName)
		end
	end
end

local function normalizedGradientName(name)
	return string.lower((name:gsub("%s+", "")))
end

local function setNametagGradient(refs, preferredNames, fallbackNames)
	local valueLabel = refs.Value
	if not valueLabel then return end

	local gradients = {}

	for _, obj in ipairs(valueLabel:GetDescendants()) do
		if obj:IsA("UIGradient") then
			obj.Enabled = false
			gradients[normalizedGradientName(obj.Name)] = obj
		end
	end

	local function tryNames(names)
		for _, name in ipairs(names or {}) do
			local gradient = gradients[normalizedGradientName(name)]
			if gradient then
				gradient.Enabled = true
				return true
			end
		end
		return false
	end

	if not tryNames(preferredNames) then
		tryNames(fallbackNames)
	end
end

local function setNametagButtonEnabled(refs, enabled)
	local button = refs.Button
	if not button then return end

	button.Active = enabled
	button.AutoButtonColor = enabled

	pcall(function()
		button.Interactable = enabled
	end)
end

local function getNametagState(tagKey, definition)
	if isNametagEquipped(tagKey) then
		return "Equipped"
	end

	if ownsNametag(tagKey) then
		return "Owned"
	end

	local purchaseType = normalizePurchaseType(definition.PurchaseType)

	if purchaseType == "Coins" or purchaseType == "Gems" then
		return "Sale"
	elseif purchaseType == "Quest" then
		return "QuestLocked"
	end

	return "Locked"
end

local function shouldDisplayNametag(tagKey, definition)
	if ownsNametag(tagKey) then
		return true
	end

	local purchaseType = normalizePurchaseType(definition.PurchaseType)

	-- These are achievement / limited tags. Don't reveal them as purchasable.
	if purchaseType == "Event" or purchaseType == "Exclusive" then
		return false
	end

	return true
end

local function getPurchaseGradientNames(purchaseType)
	if purchaseType == "Coins" then
		return {"Coin", "Coins"}
	elseif purchaseType == "Gems" then
		return {"Gem", "Gems"}
	elseif purchaseType == "Quest" then
		return {"Quest"}
	elseif purchaseType == "Badge" then
		return {"Badge"}
	elseif purchaseType == "Exclusive" then
		return {"Exclusive"}
	end

	return {}
end

local function refreshNametagCard(tagKey)
	local state = _nametagCards[tagKey]
	if not state then return end

	local definition = state.definition
	local refs = state.refs
	local purchaseType = normalizePurchaseType(definition.PurchaseType)
	local status = getNametagState(tagKey, definition)

	refs.Card.Visible = shouldDisplayNametag(tagKey, definition)

	if not refs.Card.Visible then
		return
	end

	if status == "Equipped" then
		setOnlyStateImage(refs, "Equipped")
		refs.Value.Text = "Equipped"
		setNametagButtonEnabled(refs, false)
		setNametagGradient(
			refs,
			{"Equipped"},
			getPurchaseGradientNames(purchaseType)
		)

	elseif status == "Owned" then
		setOnlyStateImage(refs, "Equip")
		refs.Value.Text = "Equip"
		setNametagButtonEnabled(refs, true)
		setNametagGradient(
			refs,
			{"Equip"},
			getPurchaseGradientNames(purchaseType)
		)

	elseif status == "Sale" then
		local price = math.max(0, tonumber(definition.Price) or 0)

		if purchaseType == "Gems" then
			setOnlyStateImage(refs, "Gem")
		else
			setOnlyStateImage(refs, "Coin")
		end

		refs.Value.Text = Comma(price)
		setNametagButtonEnabled(refs, true)
		setNametagGradient(
			refs,
			getPurchaseGradientNames(purchaseType)
		)

	elseif status == "QuestLocked" then
		setOnlyStateImage(refs, "Quest")
		refs.Value.Text = "Quest"
		setNametagButtonEnabled(refs, false)
		setNametagGradient(refs, {"Quest"})

	else
		setOnlyStateImage(refs, "Locked")
		refs.Value.Text = "Locked"
		setNametagButtonEnabled(refs, false)
		setNametagGradient(
			refs,
			{"Locked"},
			getPurchaseGradientNames(purchaseType)
		)
	end
end

local function refreshAllNametagCards()
	normalizeNametagData()

	for tagKey in pairs(_nametagCards) do
		refreshNametagCard(tagKey)
	end
end

local function playNametagErrorPulse(state)
	if not state then return end

	tweenNametagScale(state, 0.96, 0.06)

	task.delay(0.07, function()
		if state.refs.Card and state.refs.Card.Parent then
			tweenNametagScale(
				state,
				1,
				0.18,
				Enum.EasingStyle.Back
			)
		end
	end)

	local sounds = gui:FindFirstChild("Sounds")
	local errorSound = sounds and (
		sounds:FindFirstChild("Error")
			or sounds:FindFirstChild("Denied")
	)

	if errorSound then
		errorSound:Play()
	end
end

local function predictNametagInteraction(tagKey)
	local state = _nametagCards[tagKey]
	if not state then return false end

	local definition = state.definition
	local purchaseType = normalizePurchaseType(definition.PurchaseType)
	local status = getNametagState(tagKey, definition)

	if status == "Equipped"
		or status == "Locked"
		or status == "QuestLocked"
	then
		return false
	end

	if status == "Sale" then
		local price = math.max(0, tonumber(definition.Price) or 0)

		if purchaseType == "Coins" then
			if (playerData.Coins or 0) < price then
				playNametagErrorPulse(state)
				return false
			end

			playerData.Coins -= price

		elseif purchaseType == "Gems" then
			if (playerData.Gems or 0) < price then
				playNametagErrorPulse(state)
				return false
			end

			playerData.Gems -= price

		else
			return false
		end

		if not ownsNametag(tagKey) then
			table.insert(playerData.OwnedTagFlairs, tagKey)
			_ownedTagSet[tagKey] = true
		end

		-- Like tower purchases: buying does NOT auto-equip.
	elseif status == "Owned" then
		-- One equipped nametag at a time.
		playerData.EquippedFlairs = tagKey
	end

	refreshTopBars()
	refreshAllNametagCards()

	return true
end

local function interactNametag(tagKey)
	if _nametagBusy then
		return
	end

	local state = _nametagCards[tagKey]
	if not state then
		return
	end

	if not predictNametagInteraction(tagKey) then
		return
	end

	_nametagBusy = true
	playClick()

	tweenNametagScale(state, 0.975, 0.06)

	task.delay(0.07, function()
		if state.refs.Card and state.refs.Card.Parent then
			tweenNametagScale(
				state,
				1.025,
				0.16,
				Enum.EasingStyle.Back
			)
		end
	end)

	NametagEvent:FireServer(tagKey)

	-- Safety timeout. The server normally answers through NametagResult.
	task.delay(3, function()
		if _nametagBusy then
			_nametagBusy = false

			task.spawn(function()
				local ok, freshData = pcall(function()
					return getDataFunc:InvokeServer()
				end)

				if ok and typeof(freshData) == "table" then
					playerData = freshData
					refreshTopBars()
					refreshAllNametagCards()
				end
			end)
		end
	end)
end

local function buildNametagCard(tagKey, definition)
	local card = NametagTemplate:Clone()
	card.Name = tagKey
	card.LayoutOrder = tonumber(definition.Order) or 0
	card.Visible = false
	card.Parent = NametagScroll

	local refs = getNametagRefs(card)

	refs.TagName.Text = tostring(definition.Tag or tagKey)
	refs.Description.Text = tostring(definition.Desc or "")

	-- Preview the local player's Roblox avatar instead of the nametag's image ID.
	-- The thumbnail is fetched once for the whole shop in buildNametagShop().
	-- Show the player's display name with this card's own nametag gradient.
	local nametagDisplay = refs.Icon:WaitForChild("NametagDisplay")
	nametagDisplay.Text = player.DisplayName

	local gradientName = tostring(definition.DisplayName or tagKey)

	for _, child in ipairs(nametagDisplay:GetDescendants()) do
		if child:IsA("UIGradient") then
			child.Enabled = (child.Name == gradientName)
		end
	end
	if definition.Effect then
		nametagDisplay:SetAttribute("LobbyNametagKey",tagKey)
		CollectionService:AddTag(nametagDisplay,"LobbyNametagEffect")
	end
	local state = {
		card = card,
		refs = refs,
		definition = definition,
		scaleTween = nil,
	}

	_nametagCards[tagKey] = state

	refs.Button.Activated:Connect(function()
		interactNametag(tagKey)
	end)

	refs.Button.MouseButton1Down:Connect(function()
		if refs.Button.Active then
			tweenNametagScale(state, 0.975, 0.06)
		end
	end)

	refs.Button.MouseButton1Up:Connect(function()
		if refs.Button.Active then
			tweenNametagScale(
				state,
				1.025,
				0.12,
				Enum.EasingStyle.Back
			)
		end
	end)

	card.MouseEnter:Connect(function()
		if refs.Button.Active then
			tweenNametagScale(state, 1.025, 0.12)
		end
	end)

	card.MouseLeave:Connect(function()
		tweenNametagScale(
			state,
			1,
			0.16,
			Enum.EasingStyle.Back
		)
	end)

	refreshNametagCard(tagKey)
end

local function buildNametagShop()
	if _nametagBuilt then
		refreshAllNametagCards()
		return
	end

	_nametagBuilt = true
	NametagTemplate.Visible = false

	--[[pcall(function()
		NametagScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	end)]]--

	local sorted = {}

	for tagKey, definition in pairs(NametagModule) do
		table.insert(sorted, {
			Key = tagKey,
			Definition = definition,
		})
	end

	table.sort(sorted, function(a, b)
		local aOrder = tonumber(a.Definition.Order) or 0
		local bOrder = tonumber(b.Definition.Order) or 0

		if aOrder == bOrder then
			return a.Key < b.Key
		end

		return aOrder < bOrder
	end)

	for _, entry in ipairs(sorted) do
		buildNametagCard(entry.Key, entry.Definition)
	end

	-- Request the avatar thumbnail once, then populate every nametag preview.
	-- Runs asynchronously so a slow thumbnail request won't delay the shop.
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(
				player.UserId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size420x420
			)
		end)

		if ok and image then
			for _, cardState in pairs(_nametagCards) do
				local iconFrame = cardState.refs.Icon
				local avatar = iconFrame and iconFrame:FindFirstChild("PlayerIcon")
				if avatar and (avatar:IsA("ImageLabel") or avatar:IsA("ImageButton")) then
					avatar.Image = image
				end
			end
		end
	end)

	refreshAllNametagCards()
end

local function refreshNametagDataAsync()
	task.spawn(function()
		local ok, freshData = pcall(function()
			return getDataFunc:InvokeServer()
		end)

		if ok and typeof(freshData) == "table" then
			playerData = freshData
			refreshTopBars()
			refreshAllNametagCards()
		end
	end)
end

local function showNametagShop()
	buildNametagShop()
	refreshAllNametagCards()

	-- Show cached content immediately; reconcile server data in the background.
	refreshNametagDataAsync()

	for _, state in pairs(_nametagCards) do
		if state.card.Visible then
			state.refs.Scale.Scale = 0.985
			tweenNametagScale(
				state,
				1,
				0.18,
				Enum.EasingStyle.Back
			)
		end
	end
end

NametagResult.OnClientEvent:Connect(function(success, freshData, message, tagKey, action)
	_nametagBusy = false

	if typeof(freshData) == "table" then
		playerData = freshData
	end

	refreshTopBars()
	refreshAllNametagCards()

	local state = tagKey and _nametagCards[tagKey]

	if success then
		if state then
			tweenNametagScale(
				state,
				1.045,
				0.10,
				Enum.EasingStyle.Back
			)

			task.delay(0.11, function()
				if state.refs.Card and state.refs.Card.Parent then
					tweenNametagScale(
						state,
						1,
						0.16,
						Enum.EasingStyle.Back
					)
				end
			end)
		end
	else
		playNametagErrorPulse(state)
	end
end)

-- ============================================================
--  Animation helpers
-- ============================================================

local ANIM_SPEEDS = {
	Behemoth=0.25, Juggernaut=0.50, Phaser=0.08,
	Tuber=0.08, Shotgunner=0.10, Elf=0.10,
}

local function playAnimation(object, animName)
	local controller = object:FindFirstChild("AnimationController")
	local folder     = object:FindFirstChild("Animations")
	if not (controller and folder) then return end
	local animObj = folder:FindFirstChild(animName)
	if not animObj then
		warn("Animation '" .. animName .. "' not found on", object.Name)
		return
	end
	local animator = controller:FindFirstChild("Animator")
		or Instance.new("Animator", controller)
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		if track.Name == animName then
			local speed = ANIM_SPEEDS[object.Name]
			if speed then track:AdjustSpeed(speed) end
			return
		end
	end
	local track = animator:LoadAnimation(animObj)
	track:Play()
	local speed = ANIM_SPEEDS[object.Name]
	if speed then track:AdjustSpeed(speed) end
end

-- ============================================================
--  Viewport builder
-- ============================================================

local function buildViewport(viewportFrame, towerModel, angleYDeg)
	-- Reuse one camera instead of creating another every refresh.
	local camera = viewportFrame:FindFirstChild("ShopViewportCamera")
	if not camera then
		camera = Instance.new("Camera")
		camera.Name = "ShopViewportCamera"
		camera.Parent = viewportFrame
	end

	viewportFrame.CurrentCamera = camera
	camera.CFrame = towerModel.PrimaryPart.CFrame
		* CFrame.Angles(0, math.rad(angleYDeg), 0)
		* CFrame.new(0, 0, 2)

	playAnimation(towerModel, "Idle")
end

-- Replaces the model inside a viewport frame's WorldModel.
-- Safe to call from any thread; previous model is destroyed first.
local function swapViewportModel(viewportFrame, srcModel, angleYDeg)
	if not srcModel then return end
	local worldModel = viewportFrame:FindFirstChild("WorldModel")
	if not worldModel then return end

	-- Destroy old model(s)
	for _, child in ipairs(worldModel:GetChildren()) do
		child:Destroy()
	end

	local m = srcModel:Clone()
	m.Parent = worldModel
	buildViewport(viewportFrame, m, angleYDeg)
end

-- ============================================================
--  Tower grid icons and detail preview refresh after equip/unequip
-- ============================================================

local function refreshTowerButtonIcon(btn, towerName)
	local icon = btn:FindFirstChild("Icon")
	if not icon or not (icon:IsA("ImageLabel") or icon:IsA("ImageButton")) then return end

	local icons = TowerIcons[towerName] or {}
	local iconData
	for skinKey, skin in pairs(SkinModule[towerName] or {}) do
		if isSkinSelected(skinKey) or (skin.SkinName and isSkinSelected(skin.SkinName)) then
			iconData = icons[skinKey] or icons[skin.SkinName]
			break
		end
	end
	local id = iconData and iconData.IconID
	if not id or id == "" then id = icons[towerName] and icons[towerName].IconID end
	if not id or id == "" then id = towers[towerName] and towers[towerName].ImageAsset end
	id = tostring(id or "")
	icon.Image = if id:match("^%d+$") then "rbxassetid://" .. id else id
	icon.Visible = true
end

local function refreshViewportForTower(towerName)
	local btn = _towerButtons[towerName]
	if btn then refreshTowerButtonIcon(btn, towerName) end

	local towerRepo = TowerRepo:FindFirstChild(towerName)
	if not towerRepo then return end

	-- Find equipped skin for this tower (if any)
	local equippedSkinKey = nil
	for skinKey in pairs(SkinModule[towerName] or {}) do
		if isSkinSelected(skinKey) then equippedSkinKey = skinKey; break end
	end

	local src = (equippedSkinKey and towerRepo:FindFirstChild(equippedSkinKey))
		or towerRepo:FindFirstChild(towerName)
	if not src then return end

	-- Detail panel viewport (tower)
	local panel = _detailPanels["tower:" .. towerName]
	if panel and panel.Visible then
		task.spawn(function()
			swapViewportModel(panel.Viewport.ViewportFrame, src, -220)
		end)
	end
end

-- ============================================================
--  Purchase button state
--  Keys namespaced as "tower:Name" or "skin:Name" to avoid collisions.
-- ============================================================

local _purchaseState = {}

local function applyPurchaseState(panelKey, btn, status, price, isGem, canAfford)
	local key = status .. "|" .. tostring(price) .. "|" .. tostring(isGem) .. "|" .. tostring(canAfford)
	if _purchaseState[panelKey] == key then return end
	_purchaseState[panelKey] = key

	local p = btn.Buy.Buttons.Purchase
	p.UIStroke.CanAffordCoins.Enabled = false
	p.UIStroke.CanAffordGems.Enabled  = false
	p.UIStroke.General.Enabled        = false
	p.UIStroke.CantAfford.Enabled     = false

	if status == "Sale" then
		if isGem then
			p.GemUpgradeName.Text        = Comma(price)
			p.CoinUpgradeName.Visible    = false
			p.GemUpgradeName.Visible     = true
			p.GeneralUpgradeName.Visible = false
			p.CoinIcon.Visible           = false
			p.GemIcon.Visible            = true
			if canAfford then
				p.UIStroke.CanAffordGems.Enabled = true
			else
				p.UIStroke.CantAfford.Enabled = true
			end
		else
			p.CoinUpgradeName.Text       = Comma(price)
			p.CoinUpgradeName.Visible    = true
			p.GemUpgradeName.Visible     = false
			p.GeneralUpgradeName.Visible = false
			p.CoinIcon.Visible           = true
			p.GemIcon.Visible            = false
			if canAfford then
				p.UIStroke.CanAffordCoins.Enabled = true
			else
				p.UIStroke.CantAfford.Enabled = true
			end
		end
	elseif status == "Owned" then
		p.GeneralUpgradeName.Text    = "Equip"
		p.CoinUpgradeName.Visible    = false
		p.GemUpgradeName.Visible     = false
		p.GeneralUpgradeName.Visible = true
		p.CoinIcon.Visible           = false
		p.GemIcon.Visible            = false
		p.UIStroke.General.Enabled   = true
	elseif status == "Equip" then
		p.GeneralUpgradeName.Text    = "Unequip"
		p.CoinUpgradeName.Visible    = false
		p.GemUpgradeName.Visible     = false
		p.GeneralUpgradeName.Visible = true
		p.CoinIcon.Visible           = false
		p.GemIcon.Visible            = false
		p.UIStroke.General.Enabled   = true
	end
end

-- ============================================================
--  Lightweight panel label refresh
-- ============================================================

-- Refreshes only the Equip/Unequip label on a tower detail panel.
local function setPurchaseTextFor(towerName)
	local panel = _detailPanels["tower:" .. towerName]
	if not panel then return end
	local status = getItemStatus(towerName)
	local label  = panel.Buy.Buttons.Purchase.GeneralUpgradeName
	if status == "Owned" then label.Text = "Equip"
	elseif status == "Equip" then label.Text = "Unequip"
	end
end

-- Refreshes only the Equip/Unequip label on a skin detail panel.
local function setPurchaseTextForSkin(skinName)
	local panel = _detailPanels["skin:" .. skinName]
	if not panel then return end
	local status = getSkinStatus(skinName)
	local label  = panel.Buy.Buttons.Purchase.GeneralUpgradeName
	if status == "Owned" then label.Text = "Equip"
	elseif status == "Equip" then label.Text = "Unequip"
	end
end

-- ============================================================
--  Optimistic equip/unequip
-- ============================================================

local function predictEquipToggle(itemName)
	if not ownsTower(itemName) then return end
	if isTowerSelected(itemName) then removeFromArray(playerData.SelectedTowers, itemName)
	else table.insert(playerData.SelectedTowers, itemName) end
end

-- towerName is required so we can clear sibling skins' Equipped badges
local function predictEquipToggleSkin(towerName, skinName)
	if not ownsSkin(skinName) then return end
	if isSkinSelected(skinName) then
		-- Unequip this skin
		removeFromArray(playerData.SelectedSkins, skinName)
	else
		-- Unequip every other skin that belongs to this tower first,
		-- so only one skin shows as Equipped at a time.
		for sibKey, sib in pairs(SkinModule[towerName] or {}) do
			if sib.SkinName ~= skinName and isSkinSelected(sib.SkinName) then
				removeFromArray(playerData.SelectedSkins, sib.SkinName)
				-- Clear the sibling's grid button badge immediately
				if _skinButtons[towerName] and _skinButtons[towerName][sib.SkinName] then
					_skinButtons[towerName][sib.SkinName].Equipped.Visible = false
				end
				-- Clear the sibling panel label too (if it exists)
				setPurchaseTextForSkin(sib.SkinName)
			end
		end
		table.insert(playerData.SelectedSkins, skinName)
	end
end

-- ============================================================
--  Server interactions
-- ============================================================

local function interactItem(towerName)
	playClick()
	predictEquipToggle(towerName)
	refreshTowerEquippedStroke(towerName)
	setPurchaseTextFor(towerName)
	refreshTopBars()

	local ok, data = pcall(function()
		return interactItemFunc:InvokeServer(towerName)
	end)

	if ok and data then
		playerData = data
	else
		predictEquipToggle(towerName)  -- rollback
		setPurchaseTextFor(towerName)
	end
	refreshTopBars()
	-- Reconcile the optimistic indicator with authoritative server data.
	refreshAllTowerEquippedStrokes()
	-- Keep the grid icon and open preview in sync with equipped state
	refreshViewportForTower(towerName)
end

local function interactSkin(towerName, skinName)
	playClick()
	predictEquipToggleSkin(towerName, skinName)
	setPurchaseTextForSkin(skinName)
	refreshTopBars()

	local ok, data = pcall(function()
		return ReplicatedStorage.InteractSkin:InvokeServer(skinName)
	end)

	if ok and data then
		playerData = data
	else
		predictEquipToggleSkin(towerName, skinName)  -- rollback
		setPurchaseTextForSkin(skinName)
	end
	refreshTopBars()

	-- Refresh skin grid button badge visibility
	if _skinButtons[towerName] then
		local btn = _skinButtons[towerName][skinName]
		if btn then
			btn.Equipped.Visible    = isSkinSelected(skinName)
			btn.Requirement.Visible = not ownsSkin(skinName)
		end
	end

	-- Refresh the grid icon and open detail preview for the selected skin.
	refreshViewportForTower(towerName)
end

-- ============================================================
--  UpdateUI event
-- ============================================================

local LoadSkins
local refreshContractCards -- forward declaration: UpdateUI is connected above contract functions

updateUI.OnClientEvent:Connect(function(newData)
	playerData = newData
	if LoadSkins and activeSkinsTower and ShopSkinArea.Visible and _skinButtons[activeSkinsTower] and not skinGridComplete(activeSkinsTower,_skinButtons[activeSkinsTower]) then
		LoadSkins(activeSkinsTower)
	end
	refreshTopBars()
	refreshAllTowerEquippedStrokes()
	for towerName, btn in pairs(_towerButtons) do refreshTowerButtonIcon(btn, towerName) end
	refreshAllNametagCards()
	refreshContractCards()

	-- Refresh whichever panel is currently open
	if activePanelKey then
		local panel = _detailPanels[activePanelKey]
		if panel then
			-- Determine if it's a tower or skin panel from the key prefix
			local kind, name = activePanelKey:match("^(%a+):(.+)$")
			if kind == "tower" then
				setPurchaseTextFor(name)
			elseif kind == "skin" then
				setPurchaseTextForSkin(name)
			end
		end
	end
end)

-- Closes the skin grid and resets the relevant tower panel's skins button.
-- Safe to call even if the skin grid is already closed.
local function closeSkinGrid()
	ShopSkinArea.Visible  = false
	ShopTowerArea.Visible = true
	if skinGridOpenForTower then
		setSkinsBtnState(_detailPanels["tower:" .. skinGridOpenForTower], false)
		skinGridOpenForTower = nil
	end
end

-- ============================================================
--  Detail panel visibility  (hide old, show new — no Destroy)
-- ============================================================

local function showDetailPanel(key)
	if activePanelKey and activePanelKey ~= key then
		local old = _detailPanels[activePanelKey]
		if old then old.Visible = false end
	end
	activePanelKey = key
	local panel = _detailPanels[key]
	if panel then
		panel.Visible = true
		-- If this is a tower panel, sync its skins button stroke to current grid state
		local kind, name = key:match("^(%a+):(.+)$")
		if kind == "tower" then
			setSkinsBtnState(panel, skinGridOpenForTower == name)
		end
	end
end

-- ============================================================
--  LoadSkins  —  show skin grid for a given tower
-- ============================================================

LoadSkins = function(towerName)
	ShopSkinArea.Visible  = true
	ShopTowerArea.Visible = false
	skinGridOpenForTower  = towerName

	-- Update the currently-open tower panel's skins button (not the shared template)
	local towerPanelKey = "tower:" .. towerName
	setSkinsBtnState(_detailPanels[towerPanelKey], true)

	-- Hide the shared SkinName header; each skin panel carries its own labels
	gui.Shop.Towers.Template.Viewport.SkinName.Visible = false

	ShopSkinArea.NoSkins.Visible = false

	gui.Shop.Towers.Template.Viewport.Defense.Visible = false
	gui.Shop.Towers.Template.Viewport.Offense.Visible = false
	gui.Shop.Towers.Template.Viewport.Support.Visible = false

	-- Keep the tower detail panel visible so its skins button remains clickable.
	-- Only hide a skin panel if one was open (user navigated skin→skin).
	if activePanelKey then
		local kind = activePanelKey:match("^(%a+):")
		if kind == "skin" then
			local old = _detailPanels[activePanelKey]
			if old then old.Visible = false end
			activePanelKey = nil
		end
		-- If kind == "tower", leave it visible and keep activePanelKey set.
	end

	local towerSkins = SkinModule[towerName]
	if not towerSkins then
		warn("No skins found for tower:", towerName)
		-- Clear any buttons left over from the previously viewed tower
		for _, child in ipairs(SkinitemsFrame:GetChildren()) do
			if child:IsA("ImageButton") and child.Name ~= "Template" then
				child:Destroy()
			end
		end
		activeSkinsTower = nil
		ShopSkinArea.NoSkins.Visible = true
		return
	end

	-- If we already built buttons for this tower, just refresh their states
	if activeSkinsTower == towerName and _skinButtons[towerName] and skinGridComplete(towerName,_skinButtons[towerName]) then
		for skinName, btn in pairs(_skinButtons[towerName]) do
			btn.Equipped.Visible    = isSkinSelected(skinName)
			btn.Requirement.Visible = not ownsSkin(skinName)
		end
		return
	end

	local previousSkinsTower = activeSkinsTower
	activeSkinsTower = towerName

	-- Destroy old skin buttons from a *different* tower.
	for _, child in ipairs(SkinitemsFrame:GetChildren()) do
		if child:IsA("ImageButton") and child.Name ~= "Template" then
			child:Destroy()
		end
	end

	-- Release destroyed instance references too, so old card tables can GC.
	if previousSkinsTower and previousSkinsTower ~= towerName then
		_skinButtons[previousSkinsTower] = nil
	end

	_skinButtons[towerName] = {}

	local towerRepo = TowerRepo:FindFirstChild(towerName)

	for skinKey, skin in pairs(towerSkins) do
		if not (skin.OnSale or ownsSkin(skin.SkinName)) then continue end

		local btn = SkinBtnTemplate:Clone()
		btn.Name           = skin.SkinName
		btn.TowerName.Text = skin.SkinName
		btn.Image          = skin.ImageAsset
		btn.LayoutOrder    = tonumber(skin.LayoutOrder)
		btn.Visible        = true
		btn.Parent         = SkinitemsFrame

		local owned = ownsSkin(skin.SkinName)
		btn.Requirement.Visible = not owned
		if not owned then
			if skin.GemTower then
				btn.Requirement.Gems.Visible              = true
				btn.Requirement.Coins.Visible             = false
				btn.Requirement.Gems.GemUpgradeName.Text  = tostring(skin.Price)
			else
				btn.Requirement.Gems.Visible               = false
				btn.Requirement.Coins.Visible              = true
				btn.Requirement.Coins.CoinUpgradeName.Text = tostring(skin.Price)
			end
		end
		btn.Equipped.Visible = isSkinSelected(skin.SkinName)

		_skinButtons[towerName][skin.SkinName] = btn

		-- Build thumbnail viewport concurrently
		task.spawn(function()
			if not towerRepo then return end
			local srcModel = towerRepo:FindFirstChild(skinKey) or towerRepo:FindFirstChild(towerName)
			if srcModel then
				swapViewportModel(btn.ViewportFrame, srcModel, -172)
			end
		end)

		btn.Activated:Connect(function()
			playClick()

			local panelKey = "skin:" .. skin.SkinName

			-- Create detail panel once
			if not _detailPanels[panelKey] then
				local panel = ShopTemplate:Clone()
				panel.Name                 = skin.SkinName
				panel.Buy.Description.Text = skin.Description or ""
				panel.LayoutOrder          = tonumber(skin.LayoutOrder)
				panel.Visible              = false
				panel.Parent               = itemFrameShop.Towers

				-- Skin name labels live on the panel itself
				-- (so they don't clobber the shared Template node)
				panel.Viewport.SkinName.Visible           = true
				panel.Viewport.SkinName.Main.Text         = skin.SkinName
				panel.Viewport.SkinName.Secondary.Text    = skin.SkinName

				-- Detail viewport
				task.spawn(function()
					if not towerRepo then return end
					local srcModel = towerRepo:FindFirstChild(skinKey) or towerRepo:FindFirstChild(towerName)
					if srcModel then
						swapViewportModel(panel.Viewport.ViewportFrame, srcModel, -220)
					end
				end)

				-- Skins toggle button — closes the skin grid and returns to tower list
				panel.Buy.Buttons.Skins.Upgrade.Activated:Connect(function()
					if ShopSkinArea.Visible then
						closeSkinGrid()
					else
						LoadSkins(towerName)
					end
				end)

				-- Purchase button — passes towerName so interactSkin can refresh
				-- the correct grid button and the tower's viewport.
				panel.Buy.Buttons.Purchase.Upgrade.Activated:Connect(function()
					interactSkin(towerName, skin.SkinName)
				end)

				_detailPanels[panelKey] = panel
			end

			-- Show / update the panel
			showDetailPanel(panelKey)

			local panel    = _detailPanels[panelKey]
			local status   = getSkinStatus(skin.SkinName)
			local canAfford = skin.GemTower
				and (playerData.Gems  >= skin.Price)
				or  (playerData.Coins >= skin.Price)
			applyPurchaseState(panelKey, panel, status, skin.Price, skin.GemTower, canAfford)
			setPurchaseTextForSkin(skin.SkinName)
		end)
	end
end

-- ============================================================
--  buildTowerButton  —  creates ONE button for a tower and
--  stores it in _towerButtons.  Called once per tower.
-- ============================================================

local NewTowersList = {
	"",
}

local function buildTowerButton(tower, hasAprilBadge)
	local btn = TowerTemplate:Clone()
	btn.Name           = tower.Name
	btn.TowerName.Text = tower.Name
	btn.Image          = tower.ImageAsset
	refreshTowerButtonIcon(btn, tower.Name)
	btn.LayoutOrder    = tonumber(tower.LayoutOrder)

	--[[btn.UIStroke.Hardcore.Enabled  = false]]--
	--[[btn.UIStroke.Normal.Enabled    = false]]--
	--[[btn.UIStroke.Pvp.Enabled       = false]]--
	--[[btn.UIStroke.Event.Enabled     = false]]--
	--[[btn.UIStroke.Excusive.Enabled  = false]]--
	--[[if     tower.GemTower              then btn.UIStroke.Hardcore.Enabled = true
	elseif tower.Golden              then btn.UIStroke.Pvp.Enabled      = true
	elseif tower.Layout == "Event"     then btn.UIStroke.Event.Enabled    = true
	elseif tower.Layout == "Exclusive" then btn.UIStroke.Excusive.Enabled = true
	else                                    btn.UIStroke.Normal.Enabled   = true
	end]]--

	if table.find(NewTowersList, btn.Name) then
		btn.NewTower.Visible = true
	else
		btn.NewTower.Visible = false
	end

	local visible = tower.OnSale or ownsTower(tower.Name)
	if     tower.Name == "War Machine"      then visible = ownsTower("War Machine")
	elseif tower.Name == "impasta"          then visible = ownsTower("impasta")
	elseif tower.Name == "Golden Pistoleer" then visible = ownsTower("Golden Pistoleer")
	end
	btn.Visible = visible

	btn.Parent = itemsFrame:FindFirstChild(tower.ShopLayout)

	btn.Activated:Connect(function()
		playClick()
		local towerRepo = TowerRepo:FindFirstChild(tower.Name)

		local panelKey = "tower:" .. tower.Name

		-- Create detail panel once
		if not _detailPanels[panelKey] then
			local panel = ShopTemplate:Clone()
			panel.Name                 = tower.Name
			panel.Buy.Description.Text = tower.Description
			panel.LayoutOrder          = tonumber(tower.LayoutOrder)
			panel.Visible              = false
			panel.Parent               = itemFrameShop.Towers

			-- slected effect on btn that corresponds with the tower

			-- SkinName section is not used on tower panels
			panel.Viewport.SkinName.Visible = false

			-- Static labels (set once)
			panel.Viewport.Exclusive.Visible    = (tower.Layout  == "Exclusive")
			panel.Viewport.Hardcore.Visible     = (tower.Layout  == "Hardcore")
			panel.Viewport.Event.Visible        = (tower.Layout  == "Event")
			panel.Viewport.Golden.Visible       = (tower.Golden  == true)
			panel.Viewport.Defense.Visible      = (tower.Defense == true)
			panel.Viewport.Offense.Visible      = (tower.Offense == true)
			panel.Viewport.Support.Visible      = (tower.Support == true)
			panel.Viewport.Discontinued.Visible =
				not tower.OnSale
				and tower.Layout ~= "Event"
				and tower.Layout ~= "Exclusive"
				and tower.Name   ~= "Outlaw"
				and tower.Name   ~= "Tree"

			-- Detail viewport
			task.spawn(function()
				if not towerRepo then return end
				local src = towerRepo:FindFirstChild(tower.Name)
				if src then
					swapViewportModel(panel.Viewport.ViewportFrame, src, -220)
				end
			end)

			-- Skins button
			panel.Buy.Buttons.Skins.Upgrade.Activated:Connect(function()
				if ShopSkinArea.Visible then
					closeSkinGrid()
				else
					LoadSkins(tower.Name)
				end
			end)

			-- Purchase button
			panel.Buy.Buttons.Purchase.Upgrade.Activated:Connect(function()
				interactItem(tower.Name)
			end)

			_detailPanels[panelKey] = panel
		end

		-- Show panel and update dynamic state
		showDetailPanel(panelKey)

		local panel = _detailPanels[panelKey]

		-- PVP lock (dynamic — can change between opens)
		if tower.PVPTower then
			local meetsReq = playerData.PVPWins >= tower.WinRequirement
			panel.Buy.Buttons.Purchase.Requirement.Visible  = not meetsReq
			panel.Buy.Buttons.Purchase.Upgrade.Interactable = meetsReq
			panel.Buy.Buttons.Purchase.Upgrade.Active       = meetsReq
			panel.Viewport.Requirement.Visible              = not meetsReq
			if not meetsReq then
				panel.Viewport.Requirement.UpgradeName.Text =
					tower.WinRequirement .. " PVP WINS REQUIRED"
			end
		else
			panel.Buy.Buttons.Purchase.Requirement.Visible  = false
			panel.Buy.Buttons.Purchase.Upgrade.Interactable = true
			panel.Buy.Buttons.Purchase.Upgrade.Active       = true
			panel.Viewport.Requirement.Visible              = false
		end

		-- Refresh detail panel viewport to match currently-equipped skin
		task.spawn(function()
			if not towerRepo then return end
			local equippedSkin = nil
			for skinKey in pairs(SkinModule[tower.Name] or {}) do
				if isSkinSelected(skinKey) then equippedSkin = skinKey; break end
			end
			local src = (equippedSkin and towerRepo:FindFirstChild(equippedSkin))
				or towerRepo:FindFirstChild(tower.Name)
			if src then
				swapViewportModel(panel.Viewport.ViewportFrame, src, -220)
			end
		end)

		local status    = getItemStatus(tower.Name)
		local canAfford = tower.GemTower
			and (playerData.Gems  >= tower.Price)
			or  (playerData.Coins >= tower.Price)
		applyPurchaseState(panelKey, panel, status, tower.Price, tower.GemTower, canAfford)
		setPurchaseTextFor(tower.Name)
	end)

	_towerButtons[tower.Name] = btn
	refreshTowerEquippedStroke(tower.Name)
end

-- ============================================================
--  refreshTowerButtonStates  —  updates lock overlays on existing
--  buttons using current playerData.  No rebuild.
-- ============================================================

local function refreshTowerButtonStates(hasAprilBadge)
	for _, tower in pairs(towers) do
		local btn = _towerButtons[tower.Name]
		if not btn then continue end
		refreshTowerButtonIcon(btn, tower.Name)

		if tower.LevelReq and playerData.Level < tower.LevelReqNum and not ownsTower(tower.Name) then
			btn.Active = false
			btn.Requirement2.Visible = true
			btn.Requirement2.UpgradeName.Text = "Level " .. tower.LevelReqNum
		elseif tower.Quest and not ownsTower(tower.Name) then
			btn.Active = false
			btn.Requirement.Visible = true
			btn.Requirement.UpgradeName.Text = "QUEST TOWER"
		else
			btn.Active = true
			btn.Requirement.Visible  = false
			btn.Requirement2.Visible = false
		end

		local visible = tower.OnSale or ownsTower(tower.Name)
		if     tower.Name == "War Machine"      then visible = ownsTower("War Machine")
		elseif tower.Name == "impasta"          then visible = ownsTower("impasta")
		elseif tower.Name == "Golden Pistoleer" then visible = ownsTower("Golden Pistoleer")
		elseif tower.Name == "Golden Heavy" then visible = ownsTower("Golden Heavy")
		end
		btn.Visible = visible
		refreshTowerEquippedStroke(tower.Name)
	end
end

-- ============================================================
--  updateItems  —  called on shop open
-- ============================================================

local _itemsBuilt = false

local function updateItems()
	refreshTopBars()

	ShopSkinArea.Visible  = false
	ShopTowerArea.Visible = true
	gui.Shop.Towers.Template.Viewport.SkinName.Visible = false


	local hasAprilBadge = hasBadge(AprilBadgeId)
	local hasHardBadge = hasBadge(4414807599567797)
	local hasHallowsEveEasyBadge = hasBadge(1641598118264359)
	local hasHallowsEveHardBadge = hasBadge(3022017267011238)
	local ownsHeli      = hasGamepass(HeliGamepassId)
	local ownsMotar     = hasGamepass(MortarGamepassId)

	if ownsHeli and not ownsTower("Helicopter") and not _awardedThisSession["Helicopter"] then
		_awardedThisSession["Helicopter"] = true
		task.spawn(function()
			ReplicatedStorage.Events.TowerAward:InvokeServer("Helicopter")
		end)
	end
	if ownsMotar and not ownsTower("Mortar") and not _awardedThisSession["Mortar"] then
		_awardedThisSession["Mortar"] = true
		task.spawn(function()
			ReplicatedStorage.Events.TowerAward:InvokeServer("Mortar")
		end)
	end

	if hasAprilBadge and not ownsTower("impasta") then
		table.insert(playerData.OwnedTowers, "impasta")
	end

	if (hasHallowsEveEasyBadge or hasHallowsEveHardBadge) and not ownsTower("Reaper") then
		ReplicatedStorage.AwardReward:FireServer("Tower", "Reaper")
	end

	if hasHallowsEveHardBadge and not ownsSkin("Golden Reaper") then
		ReplicatedStorage.AwardReward:FireServer("Skin", "Golden Reaper")
	end

	if hasHardBadge and not ownsSkin("Honorary Knifer") then
		ReplicatedStorage.AwardReward:FireServer("Skin", "Honorary Knifer")
	end

	-- First open: build all buttons
	if not _itemsBuilt then
		_itemsBuilt = true
		for _, tower in pairs(towers) do
			buildTowerButton(tower, hasAprilBadge)
		end
	end

	-- Every open: refresh lock/visibility states cheaply
	refreshTowerButtonStates(hasAprilBadge)

	-- Hide any open detail panel and reset skin grid state
	if activePanelKey then
		local p = _detailPanels[activePanelKey]
		if p then p.Visible = false end
		activePanelKey = nil
	end
	skinGridOpenForTower = nil
end

-- ============================================================
--  Shop section switching / open / close
-- ============================================================

local function setToolbarSelected(buttonFrame, selected)
	if not buttonFrame then return end

	local stroke = buttonFrame:FindFirstChild("UIStroke")
	if stroke then
		local selectedStroke = stroke:FindFirstChild("Selected")
		local notSelectedStroke = stroke:FindFirstChild("NotSelected")

		if selectedStroke then
			selectedStroke.Enabled = selected
		end

		if notSelectedStroke then
			notSelectedStroke.Enabled = not selected
		end
	end

	local shadow = buttonFrame:FindFirstChild("UIShadow")
	if shadow then
		shadow.Enabled = selected
	end
end

-- ============================================================
-- CONTRACTS (ported from the old rewards menu; standard quests untouched)
-- ============================================================
local ContractsUI = itemFrameShop:WaitForChild("Contracts")
local ContractScroll = ContractsUI.GeneralArea:WaitForChild("ScrollingFrame")
local ContractReward = ReplicatedStorage:WaitForChild("AwardReward")
local _contractConnections = {}
local _contractClaiming = {}
local _contractBadgeCache = {}
local _contractBaseText = {}
local _contractBaseColors = {}
local _contractsRequest = 0

-- Each row matches the old handler's actual reward requirements.
-- A multi-stat objective displays its aggregate progress in its one bar.
local function objective(key, goal) return {key = key, goal = goal} end
local function badgeObjective(id) return {badge = id, goal = 1} end
local CONTRACTS = {
	["Golden Heavy"] = {unlock="Golden Heavy", rewardType="Tower", reward="Golden Heavy", quests={
		{objective("EasyWins",150),objective("NormalWins",350),objective("HardWins",100)},
		{objective("Level",140)}, {badgeObjective(2175231252609243)} }},
	["Golden Outlaw"] = {unlock="Golden Outlaw", rewardType="Tower", reward="Golden Outlaw", quests={
		{objective("Wins",200)}, {objective("Level",80)}, {badgeObjective(2100072702339360)} }},
	["Golden Pistoleer"] = {unlock="Golden Pistoleer", rewardType="Tower", reward="Golden Pistoleer", quests={
		{objective("PVPWins",450)}, {objective("Level",175)}, {objective("Wins",250)} }},
	["Outlaw"] = {unlock="Outlaw", rewardType="Tower", reward="Outlaw", quests={
		{badgeObjective(3384167215995522)}, {objective("Level",30)} }},
	["Tree"] = {unlock="Tree", rewardType="Tower", reward="Tree", quests={
		{objective("Level",10)}, {objective("NormalWins",4)}, {badgeObjective(1397671917538574)} }},
	["War Machine"] = {unlock="War Machine", rewardType="Tower", reward="War Machine", quests={
		{objective("Wins",250)}, {badgeObjective(1983420229696714)}, {badgeObjective(4454320302279664)} }},
	["Commander"] = {unlock="CommanderFlair", rewardType="NametagFlair", reward="COMMANDER", quests={
		{objective("NormalWins",15)}, {objective("Level",35)}, {objective("Kills",69000)} }},
	["Colon3"] = {unlock="Colon3Quest", rewardType="NametagFlair", reward="Colon3", quests={
		{badgeObjective(3021881430547702)}, {objective("Level",20)} }},
	["Hardcore"] = {unlock="HARDCORE", rewardType="NametagFlair", reward="HARDCORE", quests={
		{objective("HardWins",50)}, {objective("Level",75)}, {objective("Kills",500000)} }},
}

local reaperParts,reaperDescriptions={},{}
for _,requirement in ipairs(ReaperContract.Requirements) do
 table.insert(reaperParts,{objective(requirement.Stat,requirement.Goal)})
 table.insert(reaperDescriptions,requirement.Text)
end
CONTRACTS.Reaper={unlock=ReaperContract.Unlock,rewardType="Tower",reward=ReaperContract.Reward,
 quests=reaperParts,descriptions=reaperDescriptions,price=ReaperContract.Price,currency=ReaperContract.Currency,
 strictProgress=true,autoCompleteOwned=true}

local function normalizedContractName(name)
	return string.lower(tostring(name):gsub("[^%w]", ""))
end
local CONTRACT_ALIASES = {warmachine="War Machine", commanderflair="Commander",colon3quest="Colon3",colon3flair="Colon3",hardcoreflair="Hardcore"}
local function findContract(frameName)
	local id = normalizedContractName(frameName)
	local canonical = CONTRACT_ALIASES[id]
	if canonical then return canonical, CONTRACTS[canonical] end
	for name, config in pairs(CONTRACTS) do
		if normalizedContractName(name) == id then return name, config end
	end
	return nil,nil
end
local function inArray(array, value)
	return typeof(array)=="table" and table.find(array,value)~=nil
end
local function isContractOwned(config)
	if config.rewardType == "Tower" then
		return inArray(playerData.OwnedTowers,config.reward)
	end
	return inArray(playerData.OwnedTagFlairs,config.reward) or
		inArray(playerData.OwnedTagFlairs,config.unlock) or
		(config.reward == "COMMANDER" and inArray(playerData.OwnedTagFlairs,"Commander")) or
		(config.reward == "HARDCORE" and inArray(playerData.OwnedTagFlairs,"Hardcore"))
end
local function isContractUnlocked(config)
	return inArray(playerData.UnlockedQuests,config.unlock) or
		inArray(playerData.OwnedQuests,config.unlock) or isContractOwned(config)
end
local function getContractBadge(id)
	return _contractBadgeCache[id] == true
end
local function getObjectiveProgress(parts)
	local current, needed = 0,0
	for _, part in ipairs(parts) do
		local goal=part.goal
		local value=part.badge and (getContractBadge(part.badge) and 1 or 0)
			or ReaperContract.Stat(playerData,part.key)
		current += math.clamp(value,0,goal)
		needed += goal
	end
	return current,needed
end
local function findControl(root, name)
	local control = root:FindFirstChild(name)
	if not control then return nil end
	if control:IsA("GuiButton") then return control end
	local child=control:FindFirstChild("Button") or control:FindFirstChild("Upgrade")
	if child and child:IsA("GuiButton") then return child end
	return control:FindFirstChildWhichIsA("GuiButton",true)
end
local function setControl(root,name,visible,enabled)
	local holder=root:FindFirstChild(name)
	if not holder then return end
	if holder:IsA("GuiObject") then holder.Visible=visible end
	local button=findControl(root,name)
	if button then
		button.Active=enabled
		button.AutoButtonColor=enabled
		pcall(function() button.Interactable=enabled end)
	end
end
local ROW_ORDER = {one=1,two=2,three=3,four=4,five=5,six=6,seven=7,eight=8,nine=9,ten=10}
local function getRowNumber(name)
	return tonumber(name) or ROW_ORDER[string.lower(name)]
end

-- Prefer the goal explicitly written on the new UI where it differs from legacy text.
-- The original reward eligibility check remains server-side and is not replaced by UI text.
local function getDisplayedProgress(parts, description)
	local current, needed = getObjectiveProgress(parts)
	local lower = string.lower(description or "")
	if #parts ~= 1 then return current, needed end
	local goal = tonumber(lower:match("level%s+(%d+)"))
		or tonumber(lower:match("(%d+)%s+times"))
		or tonumber(lower:match("(%d+)%s+wins"))
		or tonumber(lower:match("(%d+)%s+matches"))
	local key
	if lower:find("easy mode",1,true) then key="EasyWins"
	elseif lower:find("normal mode",1,true) then key="NormalWins"
	elseif lower:find("hard mode",1,true) then key="HardWins"
	elseif lower:find("pvp",1,true) then key="PVPWins"
	elseif lower:find("level",1,true) then key="Level"
	elseif lower:find("kill",1,true) then key="Kills"
	elseif lower:find("total",1,true) and lower:find("win",1,true) then key="Wins"
	end
	-- Only infer a statistic when the description includes a numerical target.
	-- A map/badge-only objective retains its actual badge check.
	if key and goal and goal > 0 then
		return math.max(0,tonumber(playerData[key]) or 0), goal
	end
	return current, needed
end

-- Some contract cards have no Owned icon in their purchase button.
-- Reuse the designer's existing checkmark from another contract card, without
-- needing to add an image asset ID or change the template in Studio.
local function getContractPurchaseIcon(holder, iconName)
	if not holder then return nil end
	local candidate = holder:FindFirstChild(iconName, true)
	return candidate and candidate:IsA("GuiObject") and candidate or nil
end

local function ensureContractOwnedIcon(purchaseHolder)
	local ownedIcon = getContractPurchaseIcon(purchaseHolder, "Owned")
	if ownedIcon then return ownedIcon end

	local originalIcon = getContractPurchaseIcon(purchaseHolder, "Icon")
	if not originalIcon then return nil end

	local source
	for _, otherCard in ipairs(ContractScroll:GetChildren()) do
		if otherCard:IsA("GuiObject") then
			local otherButtons = otherCard:FindFirstChild("Buttons")
			local otherPurchase = otherButtons and
				(otherButtons:FindFirstChild("Purchase") or otherButtons:FindFirstChild("Buy"))
			if otherPurchase then
				source = getContractPurchaseIcon(otherPurchase, "Owned")
				if source then break end
			end
		end
	end

	if not source then
		warn("Contracts: no Owned icon exists in any contract card; add one in Studio")
		return nil
	end

	ownedIcon = source:Clone()
	ownedIcon.Name = "Owned"
	-- Match this specific button's icon geometry instead of the source card's.
	ownedIcon.AnchorPoint = originalIcon.AnchorPoint
	ownedIcon.Position = originalIcon.Position
	ownedIcon.Size = originalIcon.Size
	ownedIcon.Rotation = originalIcon.Rotation
	ownedIcon.ZIndex = originalIcon.ZIndex
	ownedIcon.Visible = false
	ownedIcon.Parent = originalIcon.Parent
	return ownedIcon
end

local function updateContractCard(card, config)
	local unlocked=isContractUnlocked(config)
	local owned=isContractOwned(config)
	local completed=if config.autoCompleteOwned then (owned or ReaperContract.Complete(playerData)) else true
	local questsContainer=card:FindFirstChild("Quests")
	if questsContainer then
		local scroll=questsContainer:FindFirstChild("ScrollingFrame") or questsContainer
		local numbered={}
		for _,child in ipairs(scroll:GetChildren()) do
			local index=getRowNumber(child.Name)
			if index and child:IsA("GuiObject") then table.insert(numbered,{index=index,instance=child}) end
		end
		table.sort(numbered,function(a,b) return a.index<b.index end)
		for _,entry in ipairs(numbered) do
			local questRow=entry.instance
			local parts=config.quests[entry.index]
			-- Do not hide designer-created rows because their configuration is missing.
			if parts then
				local label=questRow:FindFirstChild("Quest1",true)
				local baseText=""
				if label and label:IsA("TextLabel") then
					if config.descriptions and config.descriptions[entry.index] then
						_contractBaseText[label]=config.descriptions[entry.index]
					end
					if not _contractBaseColors[label] then
						_contractBaseText[label]=_contractBaseText[label] or label.Text:gsub("%s*%[QUEST COMPLETE%]$", "")
						_contractBaseColors[label]={label.TextColor3,label.TextStrokeColor3}
					end
					baseText=_contractBaseText[label]
				end
				local current, needed
				if config.strictProgress then current,needed=getObjectiveProgress(parts) else current,needed=getDisplayedProgress(parts,baseText) end
				if owned and config.autoCompleteOwned then current=needed end
				local done=needed>0 and current>=needed
				completed=completed and done
				if label and label:IsA("TextLabel") then
					label.Text=baseText..(done and " [QUEST COMPLETE]" or "")
					local colors=_contractBaseColors[label]
					label.TextColor3=done and Color3.fromRGB(85,255,127) or colors[1]
					label.TextStrokeColor3=done and Color3.fromRGB(43,130,64) or colors[2]
				end
				local progress=questRow:FindFirstChild("Progress",true)
				if progress then
					local bar=progress:FindFirstChild("Bar",true)
					if bar and bar:IsA("GuiObject") then
						local ratio=needed>0 and math.clamp(current/needed,0,1) or 0
						bar.Size=UDim2.new(ratio,0,bar.Size.Y.Scale,bar.Size.Y.Offset)
					end
					local exp=progress:FindFirstChild("Exp",true)
					local exp1=progress:FindFirstChild("Exp1",true)
					if exp and exp:IsA("TextLabel") then exp.Text=Comma(math.floor(current)) end
					if exp1 and exp1:IsA("TextLabel") then exp1.Text=Comma(needed) end
				end
			end
		end
	end
	local completedOverlay = card:FindFirstChild("Completed")
	if completedOverlay and completedOverlay:IsA("GuiObject") then
		completedOverlay.Visible = owned
	end

	local buttons=card:FindFirstChild("Buttons")
	if buttons then
		local canClaim=completed and unlocked and not owned and not _contractClaiming[config.unlock]
		-- Keep BOTH action holders visible at all times.
		setControl(buttons,"Info",true,canClaim)
		setControl(buttons,"Claim",true,canClaim)
		setControl(buttons,"Purchase",true,not unlocked and not owned)
		setControl(buttons,"Buy",true,not unlocked and not owned)

		-- "Owned" is the purchase status, not the reward/claim status.
		local purchased = unlocked or owned
		local purchaseHolder = buttons:FindFirstChild("Purchase") or buttons:FindFirstChild("Buy")
		if purchaseHolder then
			local ownedIcon = ensureContractOwnedIcon(purchaseHolder)
			local normalIcon = getContractPurchaseIcon(purchaseHolder, "Icon")
			if ownedIcon and ownedIcon:IsA("GuiObject") then ownedIcon.Visible=purchased end
			if normalIcon and normalIcon:IsA("GuiObject") then normalIcon.Visible=not purchased end

			-- Set only the purchase button's text, not unrelated quest labels.
			local purchaseText = purchaseHolder:FindFirstChild("Value")
				or purchaseHolder:FindFirstChild("TextLabel")
				or purchaseHolder:FindFirstChild("Label")
			if not purchaseText then
				local purchaseButton=findControl(buttons,purchaseHolder.Name)
				if purchaseButton and (purchaseButton:IsA("TextButton")) then purchaseText=purchaseButton end
			end
			if purchaseText and (purchaseText:IsA("TextLabel") or purchaseText:IsA("TextButton")) then
				-- Preserve the designer's original purchase label when not owned.
				if purchaseText:GetAttribute("ContractOriginalText")==nil then
					purchaseText:SetAttribute("ContractOriginalText",purchaseText.Text)
				end
				purchaseText.Text=purchased and "Owned" or (config.price and Comma(config.price) or purchaseText:GetAttribute("ContractOriginalText"))

				-- Swap the purchase-label gradient to Owned once the contract is purchased.
				-- Restore the original gradient(s) if it is not purchased.
				for _, gradient in ipairs(purchaseText:GetDescendants()) do
					if gradient:IsA("UIGradient") then
						if gradient:GetAttribute("ContractOriginalEnabled") == nil then
							gradient:SetAttribute("ContractOriginalEnabled", gradient.Enabled)
						end
						if string.lower(gradient.Name) == "owned" then
							gradient.Enabled = purchased
						else
							gradient.Enabled = not purchased and gradient:GetAttribute("ContractOriginalEnabled") == true
						end
					end
				end
			end
		end

		local claimHolder=buttons:FindFirstChild("Info") or buttons:FindFirstChild("Claim")
		if claimHolder then
			local claimText=claimHolder:FindFirstChild("Value")
				or claimHolder:FindFirstChild("TextLabel")
				or claimHolder:FindFirstChild("Label")
			if not claimText then
				local claimButton=findControl(buttons,claimHolder.Name)
				if claimButton and claimButton:IsA("TextButton") then claimText=claimButton end
			end
			if claimText and (claimText:IsA("TextLabel") or claimText:IsA("TextButton")) then
				if claimText:GetAttribute("ContractOriginalText")==nil then
					claimText:SetAttribute("ContractOriginalText",claimText.Text)
				end
				claimText.Text=owned and "Claimed" or claimText:GetAttribute("ContractOriginalText")
			end
		end
	end
end
refreshContractCards = function()
	for _, card in ipairs(ContractScroll:GetChildren()) do
		if card:IsA("GuiObject") and not string.find(card.Name,"Title",1,true) then
			local _, config=findContract(card.Name)
			if config then updateContractCard(card,config) end
		end
	end
end
local function refreshContractBadges()
	local needed={}
	for _,config in pairs(CONTRACTS) do
		for _,parts in ipairs(config.quests) do
			for _,part in ipairs(parts) do if part.badge then needed[part.badge]=true end end
		end
	end
	for id in pairs(needed) do
		local ok, has=pcall(BadgeService.UserHasBadgeAsync,BadgeService,player.UserId,id)
		if ok then _contractBadgeCache[id]=has end
	end
	refreshContractCards()
end
local function reloadContractData()
	local ok,fresh=pcall(function() return getDataFunc:InvokeServer() end)
	if ok and typeof(fresh)=="table" then
		playerData=fresh
		refreshTopBars()
		refreshAllNametagCards()
	end
	refreshContractCards()
end
local function claimContract(config)
	if _contractClaiming[config.unlock] or isContractOwned(config) or not isContractUnlocked(config) then return end
	for _,parts in ipairs(config.quests) do
		local current,needed=getObjectiveProgress(parts)
		if current<needed then return end
	end
	_contractClaiming[config.unlock]=true
	refreshContractCards()
	playClick()
	-- Same AwardReward event and reward keys used by the old handler.
	ContractReward:FireServer(config.rewardType,config.reward)
	task.delay(0.8,function()
		reloadContractData()
		_contractClaiming[config.unlock]=nil
		refreshContractCards()
	end)
end
local function buyContract(config)
	if isContractOwned(config) or isContractUnlocked(config) then return end
	-- The old handler only checked UnlockedQuests. It did not provide a purchase API.
	-- This optional event must be implemented/verified server-side before buying can work.
	local remote=ReplicatedStorage:FindFirstChild("PurchaseQuest")
	if not remote then
		warn("Contracts: PurchaseQuest remote missing; cannot buy",config.unlock)
		return
	end
	playClick()
	if remote:IsA("RemoteFunction") then
		local ok,result=pcall(function() return remote:InvokeServer(config.unlock) end)
		if not ok or result==false then warn("Contracts: purchase rejected",config.unlock) end
	elseif remote:IsA("RemoteEvent") then
		remote:FireServer(config.unlock)
	else return end
	task.delay(0.35,reloadContractData)
end
local function bindContractCards()
	for _,card in ipairs(ContractScroll:GetChildren()) do
		if not card:IsA("GuiObject") or string.find(card.Name,"Title",1,true) then continue end
		local _,config=findContract(card.Name)
		if not config then warn("Contracts: no legacy requirements mapped for",card.Name); continue end
		local buttons=card:FindFirstChild("Buttons")
		if buttons and not _contractConnections[card] then
			_contractConnections[card]=true
			for _,name in ipairs({"Info","Claim"}) do
				local button=findControl(buttons,name)
				if button then button.Activated:Connect(function() claimContract(config) end) end
			end
			for _,name in ipairs({"Purchase","Buy"}) do
				local button=findControl(buttons,name)
				if button then button.Activated:Connect(function() buyContract(config) end) end
			end
		end
	end
end
-- ============================================================
-- CONTRACT CATEGORY FILTERS
-- Categories.Categories contains All, Evergreen, Golden, Event,
-- Nametags, Skins, etc. Each contract's StringValue Category supplies
-- the matching category button name. Selection persists while shopping.
-- ============================================================
local ContractCategoryButtons = ContractsUI.Categories:WaitForChild("Categories")
local _contractCategorySelected = {All = true}
local _contractCategoryConnected = {}

local function categorySelected(category)
	return _contractCategorySelected[category] == true
end

local function refreshContractCategoryFilters()
	local showAll = categorySelected("All")

	-- Update the actual checkmark graphic, not the button itself.
	for _, categoryFrame in ipairs(ContractCategoryButtons:GetChildren()) do
		if categoryFrame:IsA("GuiObject") then
			local checkContainer = categoryFrame:FindFirstChild("Check")
			local checkImage = checkContainer and checkContainer:FindFirstChild("Check")
			if checkImage and checkImage:IsA("GuiObject") then
				checkImage.Visible = categorySelected(categoryFrame.Name)
			end
		end
	end

	for _, card in ipairs(ContractScroll:GetChildren()) do
		if not card:IsA("GuiObject") then continue end

		local categoryValue = card:FindFirstChild("Category")
		if categoryValue and categoryValue:IsA("StringValue") then
			local category = categoryValue.Value
			card.Visible = showAll or categorySelected(category)
		elseif string.find(card.Name, "Title", 1, true) then
			-- Category dividers follow their category when their names match.
			-- Unknown headings stay visible rather than disappearing accidentally.
			local headingCategory = card.Name:gsub("Title", "")
			local headingButton = ContractCategoryButtons:FindFirstChild(headingCategory)
			if headingButton then
				card.Visible = showAll or categorySelected(headingCategory)
			else
				card.Visible = showAll
			end
		end
	end
end

local function toggleContractCategory(category)
	if category == "All" then
		table.clear(_contractCategorySelected)
		_contractCategorySelected.All = true
	else
		_contractCategorySelected.All = nil
		if _contractCategorySelected[category] then
			_contractCategorySelected[category] = nil
		else
			_contractCategorySelected[category] = true
		end

		-- Never leave the whole menu empty because every filter was unticked.
		if next(_contractCategorySelected) == nil then
			_contractCategorySelected.All = true
		end
	end
	playClick()
	refreshContractCategoryFilters()
end

local function bindContractCategoryButtons()
	for _, categoryFrame in ipairs(ContractCategoryButtons:GetChildren()) do
		if not categoryFrame:IsA("GuiObject") or _contractCategoryConnected[categoryFrame] then
			continue
		end
		local checkSelect = categoryFrame:FindFirstChild("CheckSelect")
		if checkSelect and checkSelect:IsA("GuiButton") then
			_contractCategoryConnected[categoryFrame] = true
			checkSelect.Activated:Connect(function()
				toggleContractCategory(categoryFrame.Name)
			end)
		end
	end
	refreshContractCategoryFilters()
end

local function showContractsShop()
	bindContractCards()
	bindContractCategoryButtons()
	refreshContractCards()
	refreshContractCategoryFilters()
	task.spawn(function()
		reloadContractData()
		refreshContractBadges()
	end)
end

local function showShopSection(section)
	if gui:GetAttribute("CrateOpening") then return end
	InventoryUI.Visible = (section == "Inventory")
	itemFrameShop.Nametags.Visible = (section == "Nametags")
	itemFrameShop.Contracts.Visible = (section == "Contracts")
	itemFrameShop.Towers.Visible = (section == "Towers")

	local protection=gui.Shop.Towers:FindFirstChild("CurrencyShopProtection")
	if protection then protection.Visible=false end

	setToolbarSelected(
		itemFrameShop.Buttons.Towers,
		section == "Towers"
	)

	setToolbarSelected(
		itemFrameShop.Buttons.Inventory,
		section == "Inventory"
	)

	setToolbarSelected(
		itemFrameShop.Buttons.Nametags,
		section == "Nametags"
	)
	setToolbarSelected(itemFrameShop.Buttons:FindFirstChild("Contracts"),section == "Contracts")

	if section == "Nametags" then
		showNametagShop()
	elseif section == "Contracts" then
		showContractsShop()
	end
end

local function refreshShopDataAsync()
	task.spawn(function()
		local ok, freshData = pcall(function()
			return getDataFunc:InvokeServer()
		end)

		if not ok or typeof(freshData) ~= "table" then
			return
		end

		playerData = freshData
		updateItems()
		refreshAllNametagCards()
		refreshContractCards()
	end)
end

local function toggleShop()
	if gui:GetAttribute("CrateOpening") then return end
	shopVisible = not shopVisible
	playClick()

	if shopVisible then
		-- Render immediately with cached data. Do not make the open animation
		-- wait for a server Invoke.
		updateItems()
		showShopSection("Towers")

		gui.Shop:TweenPosition(
			UDim2.new(0.5, 0, 0.5, 0),
			Enum.EasingDirection.Out,
			Enum.EasingStyle.Back,
			0.38,
			true
		)

		refreshShopDataAsync()
	else
		showShopSection("Towers")

		gui.Shop:TweenPosition(
			UDim2.new(0.5, 0, 1.5, 0),
			Enum.EasingDirection.Out,
			Enum.EasingStyle.Back,
			0.32,
			true
		)
	end
end

UIS.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UIS:GetFocusedTextBox() then
		return
	end

	if input.KeyCode == Enum.KeyCode.X then
		toggleShop()
	end
end)

-- ============================================================
--  Toolbar buttons
-- ============================================================

gui.Buttons.Shop.Button.MouseButton1Click:Connect(toggleShop)
--[[gui.Shop.Buttons.Close.Upgrade.MouseButton1Click:Connect(toggleShop)]]--

Buttons.Inventory.Button.Activated:Connect(function()
	playClick()
	showShopSection("Inventory")
end)

Buttons.Towers.Button.Activated:Connect(function()
	playClick()
	showShopSection("Towers")
end)

local contractToolbar=Buttons:FindFirstChild("Contracts")
if contractToolbar then
	local button=contractToolbar:FindFirstChild("Button")
	if button and button:IsA("GuiButton") then
		button.Activated:Connect(function()
			playClick()
			showShopSection("Contracts")
		end)
	end
end

Buttons.Nametags.Button.Activated:Connect(function()
	playClick()
	showShopSection("Nametags")
end)

gui.Buttons.Updates.Button.Activated:Connect(function()
	playClick()
	gui.News.Visible = not gui.News.Visible
end)

gui.News.Main.Close.Activated:Connect(function()
	playClick()
	gui.News.Visible = not gui.News.Visible
end)

gui.MapIndex.CloseArea.Button.Activated:Connect(function()
	playClick()
	gui.MapIndex.Visible = not gui.MapIndex.Visible
end)

gui.Buttons.Index.Button.Activated:Connect(function()
	playClick()
	gui.MapIndex.Visible = not gui.MapIndex.Visible
end)

gui.Buttons.Quests.Button.Activated:Connect(function()
	playClick()
	gui.QuestMenu.Visible = not gui.QuestMenu.Visible
end)

gui.Buttons.Pass.Button.Activated:Connect(function()
	playClick()
	gui.SeasonShop.Visible = not gui.SeasonShop.Visible
end)

gui.SeasonShop.Main.Close.Activated:Connect(function()
	gui.SeasonShop.Visible = not gui.SeasonShop.Visible
end)

gui.Buttons.Codes.Button.Activated:Connect(function()
	playClick()
	gui.Codes.Visible = not gui.Codes.Visible
end)

gui.Codes.Close.Activated:Connect(function()
	playClick()
	gui.Codes.Visible = not gui.Codes.Visible
end)

gui.Play.Button.Activated:Connect(function()
	playClick()
	gui.Matchmaking.Visible = not gui.Matchmaking.Visible
end)

gui.Matchmaking.MatchmakingMenu.Selection.Close.Activated:Connect(function()
	playClick()
	gui.Matchmaking.MatchmakingMenu.Selection.Visible = not gui.Matchmaking.MatchmakingMenu.Selection.Visible
end)

gui.Info.Coins.Add.Button.Activated:Connect(function()
	playClick()
	gui.CurrencyStore.Visible = not (gui.CurrencyStore.Visible and gui.CurrencyStore.Coins.Visible)
	gui.CurrencyStore.Coins.Visible = true
	gui.CurrencyStore.Title.CoinTitle.Visible = true
	gui.CurrencyStore.Title.GemTitle.Visible = false
	gui.CurrencyStore.Gems.Visible = false
end)

gui.Info.Gems.Add.Button.Activated:Connect(function()
	playClick()
	gui.CurrencyStore.Visible = not (gui.CurrencyStore.Visible and gui.CurrencyStore.Gems.Visible)
	gui.CurrencyStore.Gems.Visible = true
	gui.CurrencyStore.Title.GemTitle.Visible = true
	gui.CurrencyStore.Title.CoinTitle.Visible = false
	gui.CurrencyStore.Coins.Visible = false
end)

gui.CurrencyStore.Close.Activated:Connect(function()
	playClick()
	gui.CurrencyStore.Visible = not gui.CurrencyStore.Visible
end)

gui.Shop.Towers.Template.Buy.Buttons.Skins.Upgrade.Activated:Connect(function()
	if ShopSkinArea.Visible then
		closeSkinGrid()
	end
end)

-- ============================================================
--  Initial load
-- ============================================================

playerData = getDataFunc:InvokeServer() or playerData
normalizeNametagData()
NametagTemplate.Visible = false
updateItems()
