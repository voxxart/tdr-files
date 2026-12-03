-- StarterPlayerScripts/EnemyReward.client.lua
--
-- Client-only presentation for special enemy Reward payouts.
-- The server is authoritative for calculating and granting cash.
--
-- Required:
--     ReplicatedStorage
--     └─ Particles
--        └─ CashReward   (BillboardGui)
--
-- The server fires:
--     Events.EnemyReward(player only, payoutAmount, deathPosition)
--
-- Cash orbs are handled separately through the existing:
--     Events.TowerEffects.FarmOrbs
--
-- This script NEVER modifies LocalPlayer.Cash.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Events =
	ReplicatedStorage:WaitForChild("Events")

local EnemyReward =
	Events:WaitForChild("EnemyReward")

local Particles =
	ReplicatedStorage:FindFirstChild("Particles")
	or ReplicatedStorage:FindFirstChild("Particle")

if not Particles then
	warn(
		"[EnemyReward] Missing ReplicatedStorage.Particles"
	)
	return
end

local CashRewardTemplate =
	Particles:FindFirstChild("CashReward")

if not CashRewardTemplate
	or not CashRewardTemplate:IsA("BillboardGui")
then
	warn(
		"[EnemyReward] Missing BillboardGui: ReplicatedStorage.Particles.CashReward"
	)
	return
end

local VisualFolder =
	Workspace:FindFirstChild("Visual")
	or Workspace

local POP_TIME = 0.24
local HOLD_TIME = 0.78
local FADE_TIME = 0.22
local LIFETIME = POP_TIME + HOLD_TIME + FADE_TIME + 0.2

local function comma(value)
	local text =
		tostring(
			math.floor(
				tonumber(value) or 0
			)
		)

	while true do
		local changed

		text, changed =
			string.gsub(
				text,
				"^(-?%d+)(%d%d%d)",
				"%1,%2"
			)

		if changed == 0 then
			break
		end
	end

	return text
end

local function scaleUDim2(value, multiplier)
	return UDim2.new(
		value.X.Scale * multiplier,
		value.X.Offset * multiplier,
		value.Y.Scale * multiplier,
		value.Y.Offset * multiplier
	)
end

local function findAmountLabel(gui)
	local preferredNames = {
		"Cash",
		"Amount",
		"Reward",
		"Text",
	}

	for _, name in ipairs(preferredNames) do
		local object =
			gui:FindFirstChild(
				name,
				true
			)

		if object
			and object:IsA("TextLabel")
		then
			return object
		end
	end

	return gui:FindFirstChildWhichIsA(
		"TextLabel",
		true
	)
end

local function collectFadeTargets(gui)
	local textObjects = {}
	local imageObjects = {}
	local strokes = {}

	for _, object in ipairs(gui:GetDescendants()) do
		if object:IsA("TextLabel")
			or object:IsA("TextButton")
			or object:IsA("TextBox")
		then
			textObjects[#textObjects + 1] =
				object

		elseif object:IsA("ImageLabel")
			or object:IsA("ImageButton")
		then
			imageObjects[#imageObjects + 1] =
				object

		elseif object:IsA("UIStroke") then
			strokes[#strokes + 1] =
				object
		end
	end

	return textObjects, imageObjects, strokes
end

local function createAnchor(position)
	local anchor = Instance.new("Part")

	anchor.Name = "EnemyCashRewardFX"
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Position = position
	anchor.Parent = VisualFolder

	return anchor
end

-- Presentation has a fixed concurrency budget, independent of enemy count.
local active={}
local activeCount=0
local MAX_POPUPS=32
local alive=true
local function showReward(amount, deathPosition)
	if typeof(amount) ~= "number"
		or amount <= 0
		or amount ~= amount
		or amount == math.huge
		or not alive
		or activeCount >= MAX_POPUPS
		or typeof(deathPosition) ~= "Vector3"
	then
		return
	end

	local anchor =
		createAnchor(
			deathPosition
		)

	active[anchor]=true
 activeCount+=1
 anchor.Destroying:Once(function()
  if active[anchor] then active[anchor]=nil;activeCount-=1 end
 end)
 -- Register the hard cleanup before constructing or animating the popup.
 Debris:AddItem(anchor,LIFETIME)
 local popup =
  CashRewardTemplate:Clone()

	popup.Name = "CashReward"
	popup.Adornee = anchor
	popup.Enabled = true
	popup.Parent = anchor

	local amountLabel =
		findAmountLabel(popup)

	if amountLabel then
		amountLabel.Text =
			"+$"
			.. comma(amount)
	end

	local originalSize =
		popup.Size

	local originalOffset =
		popup.StudsOffsetWorldSpace

	popup.Size =
		scaleUDim2(
			originalSize,
			0.72
		)

	popup.StudsOffsetWorldSpace =
		originalOffset
	- Vector3.new(
		0,
		0.35,
		0
	)

	local textObjects, imageObjects, strokes =
		collectFadeTargets(popup)

	-- Start slightly transparent so the popup feels like it pops in rather
	-- than appearing on a single frame.
	for _, object in ipairs(textObjects) do
		object.TextTransparency =
			math.max(
				object.TextTransparency,
				0.18
			)
	end

	for _, object in ipairs(imageObjects) do
		object.ImageTransparency =
			math.max(
				object.ImageTransparency,
				0.18
			)
	end

	local popTween =
		TweenService:Create(
			popup,
			TweenInfo.new(
				POP_TIME,
				Enum.EasingStyle.Back,
				Enum.EasingDirection.Out
			),
			{
				Size = originalSize,
				StudsOffsetWorldSpace =
				originalOffset
				+ Vector3.new(
					0,
					0.35,
					0
				),
			}
		)

	popTween:Play()

	for _, object in ipairs(textObjects) do
		TweenService:Create(
			object,
			TweenInfo.new(0.14),
			{
				TextTransparency = 0,
			}
		):Play()
	end

	for _, object in ipairs(imageObjects) do
		TweenService:Create(
			object,
			TweenInfo.new(0.14),
			{
				ImageTransparency = 0,
			}
		):Play()
	end

	task.delay(
		POP_TIME + HOLD_TIME,
		function()
			if not popup.Parent then
				return
			end

			TweenService:Create(
				popup,
				TweenInfo.new(
					FADE_TIME,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In
				),
				{
					Size =
						scaleUDim2(
							originalSize,
							0.9
						),
					StudsOffsetWorldSpace =
						originalOffset
						+ Vector3.new(
							0,
							0.9,
							0
						),
				}
			):Play()

			for _, object in ipairs(textObjects) do
				if object.Parent then
					TweenService:Create(
						object,
						TweenInfo.new(
							FADE_TIME
						),
						{
							TextTransparency = 1,
							TextStrokeTransparency = 1,
						}
					):Play()
				end
			end

			for _, object in ipairs(imageObjects) do
				if object.Parent then
					TweenService:Create(
						object,
						TweenInfo.new(
							FADE_TIME
						),
						{
							ImageTransparency = 1,
						}
					):Play()
				end
			end

			for _, object in ipairs(strokes) do
				if object.Parent then
					TweenService:Create(
						object,
						TweenInfo.new(
							FADE_TIME
						),
						{
							Transparency = 1,
						}
					):Play()
				end
			end
		end
	)

	-- Anchor cleanup was scheduled before popup construction.
end

local connection=EnemyReward.OnClientEvent:Connect(showReward)
script.Destroying:Connect(function()
 alive=false;connection:Disconnect()
 for anchor in active do anchor:Destroy() end
 table.clear(active);activeCount=0
end)
