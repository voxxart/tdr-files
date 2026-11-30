local getDataFunction = game.ReplicatedStorage.GetData
local gui = script.Parent

local TowerShop = require(game.ReplicatedStorage:WaitForChild("TowerShop"))
local TowerIconsModule = require(game.ReplicatedStorage.GameModules:WaitForChild("TowerIcons"))

-- Layout colors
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

-- Returns the skin name only if that skin
-- exists under the selected tower in TowerIcons
local function getSkinForTower(towerName, skinName)
	if not towerName or not skinName then
		return nil
	end

	local towerIcons = TowerIconsModule[towerName]

	if towerIcons and towerIcons[skinName] then
		return skinName
	end

	return nil
end

-- Gets the appropriate icon for a tower/skin
local function getIcon(towerName, skinName)
	if not towerName then
		return nil
	end

	local towerIcons = TowerIconsModule[towerName]

	if not towerIcons then
		return nil
	end

	-- Use skin icon if one exists
	if skinName and towerIcons[skinName] then
		return towerIcons[skinName].IconID
	end

	-- Otherwise use the normal tower icon
	if towerIcons[towerName] then
		return towerIcons[towerName].IconID
	end

	return nil
end

local function updateSlot(slotIndex, towerName, skinName)
	local slot = gui.SelectedTowers.SelectedTowers:FindFirstChild("Slot" .. slotIndex)

	if not slot then
		return
	end

	local button = slot:FindFirstChild("Button")

	if not button then
		return
	end

	local pattern = button:FindFirstChild("Pattern")

	if not pattern then
		return
	end

	local stroke = button:FindFirstChild("UIStroke")
	local price = slot:FindFirstChild("Price")

	-- Always clear the previous icon first.
	-- This is important when a tower is removed from a slot.
	pattern.Image = ""

	-- Reset price
	if price then
		price.Text = "$0"
	end

	-- Reset stroke
	if stroke then
		stroke.Color = layoutColors.Default

		if stroke:FindFirstChild("Default") then
			stroke.Default.Enabled = true
		end

		if stroke:FindFirstChild("Excusive") then
			stroke.Excusive.Enabled = false
		end
	end

	-- No tower selected
	if not towerName or towerName == "" then
		return
	end

	-- Get icon from TowerIcons module
	local iconID = getIcon(towerName, skinName)

	if iconID then
		pattern.Image = "rbxassetid://" .. iconID
	end

	-- Get tower information
	local towerData = TowerShop[towerName]

	if not towerData then
		return
	end

	-- Set price
	if price and towerData.PlacementCost then
		price.Text = "$" .. towerData.PlacementCost
	end

	-- Update UI stroke based on tower layout
	local layoutCategory = towerData.ShopLayout

	if stroke then
		local color = layoutColors[layoutCategory] or layoutColors.Default

		stroke.Color = color

		if layoutCategory == "Exclusive" then
			if stroke:FindFirstChild("Default") then
				stroke.Default.Enabled = false
			end

			if stroke:FindFirstChild("Excusive") then
				stroke.Excusive.Enabled = true
			end
		else
			if stroke:FindFirstChild("Default") then
				stroke.Default.Enabled = true
			end

			if stroke:FindFirstChild("Excusive") then
				stroke.Excusive.Enabled = false
			end
		end
	end
end

local function updateItems()
	local playerData = getDataFunction:InvokeServer()

	if not playerData then
		return
	end

	local selectedTowers = playerData.SelectedTowers or {}
	local selectedSkins = playerData.SelectedSkins or {}

	for slotIndex = 1, 6 do
		local towerName = selectedTowers[slotIndex]
		local skinName = nil

		-- Only search for a skin if a tower exists in this slot
		if towerName then
			-- Search through the player's selected skins
			-- and find one that belongs to this tower.
			for _, selectedSkin in ipairs(selectedSkins) do
				local validSkin = getSkinForTower(towerName, selectedSkin)

				if validSkin then
					skinName = validSkin
					break
				end
			end
		end

		print(
			"Slot",
			slotIndex,
			"Tower:",
			towerName,
			"Skin:",
			skinName
		)

		updateSlot(slotIndex, towerName, skinName)
	end
end

game.ReplicatedStorage.GuiInteracted.OnClientEvent:Connect(updateItems)

updateItems()