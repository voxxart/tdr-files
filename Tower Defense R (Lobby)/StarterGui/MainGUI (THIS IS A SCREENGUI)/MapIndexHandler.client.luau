local gui = script.Parent
local MapIndex = gui:WaitForChild("MapIndex")
local ScrollingArea = MapIndex:WaitForChild("ScrollingFrame")
local Template = ScrollingArea:WaitForChild("Template")

local Maps = require(game.ReplicatedStorage:WaitForChild("MapIndex"))
local GetData = game.ReplicatedStorage:WaitForChild("GetData")

local function UpdateMaps()
	-- Get the player's data from the server
	local PlayerData = GetData:InvokeServer()

	if not PlayerData then
		warn("Failed to get PlayerData")
		return
	end

	local CompletedMaps = PlayerData.CompletedMaps or {}
	local HighestWaves = PlayerData.HighestWaves or {}

	-- Completion tracking
	local TotalCompletions = 0
	local CompletedCount = 0

	-- Keep track of maps that already exist
	local ExistingMaps = {}

	for _, MapFrame in ipairs(ScrollingArea:GetChildren()) do
		if MapFrame:IsA("GuiObject") and MapFrame ~= Template then
			ExistingMaps[MapFrame.Name] = true
		end
	end

	-- Create maps in the exact order they are listed in MapNames
	for Order, MapName in ipairs(Maps.MapNames) do
		local MapInfo = Maps.Maps[MapName]

		if MapInfo then
			local MapFrame

			-- Don't create duplicates
			if ExistingMaps[MapName] then
				MapFrame = ScrollingArea:FindFirstChild(MapName)
			else
				MapFrame = Template:Clone()
				MapFrame.Name = MapName
				MapFrame.MapName.Text = MapName .. " - " .. MapInfo.Difficulty
				MapFrame.Visible = true
				MapFrame.Parent = ScrollingArea
			end

			-- Keep the maps in the same order as MapNames
			MapFrame.LayoutOrder = Order

			-- Set map image
			local MapImage = MapFrame:FindFirstChild("MapIcon", true)

			if MapImage and MapImage:IsA("Frame") then
				MapImage.ImageLabel.Image = MapInfo.Image
			end

			-- Set highest wave
			local HighestWave = MapFrame:FindFirstChild("BestWave")

			if HighestWave and HighestWave:IsA("TextLabel") then
				HighestWave.Text = "Best Wave: " .. (HighestWaves[MapName] or 0)
			end

			-- Update medals
			local Medals = MapFrame:FindFirstChild("Medals")

			if Medals then
				local MapCompletions = CompletedMaps[MapName] or {}

				for _, Medal in ipairs(Medals:GetChildren()) do
					if Medal:IsA("ImageLabel") or Medal:IsA("ImageButton") then

						TotalCompletions += 1

						local Mode = Medal.Name

						if MapCompletions[Mode] == true then
							CompletedCount += 1
							Medal.ImageColor3 = Color3.fromRGB(255, 255, 255)
						end
					end
				end
			end
		end
	end

	-- Calculate completion percentage
	local CompletionPercentage = 0

	if TotalCompletions > 0 then
		CompletionPercentage = (CompletedCount / TotalCompletions) * 100
	end

	-- Update completion label
	local CompletedLabel = MapIndex:FindFirstChild("Completion", true)

	if CompletedLabel and CompletedLabel:IsA("Frame") then
		CompletedLabel.Label.Text = string.format("%.1f%% Complete", CompletionPercentage)
	end
end

-- Only update when the Index becomes visible
MapIndex:GetPropertyChangedSignal("Visible"):Connect(function()
	if MapIndex.Visible then
		UpdateMaps()
	end
end)

-- In case it's already visible when the script starts
if MapIndex.Visible then
	UpdateMaps()
end