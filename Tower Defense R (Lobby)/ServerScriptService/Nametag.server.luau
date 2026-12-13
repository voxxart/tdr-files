--// SERVICES
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local NametagDefinitions = require(ReplicatedStorage.GameModules:WaitForChild("Nametags"))

--// REMOTES / ASSETS
local NametagEvent = ReplicatedStorage.Events:WaitForChild("Nametag")
local template = ReplicatedStorage:WaitForChild("TitleTemplate", true)
local crown = ReplicatedStorage:WaitForChild("Crown")

local Visuals = require(game.ReplicatedStorage.EasyVisuals)


----------------------------------------------------------------
-- STATE
----------------------------------------------------------------

local PlayerUI = setmetatable({}, { __mode = "k" })
-- [player] = {
--  gui,
--  root,
--  rank,
--  level,
--  dn,
--  crownLoopId
-- }


----------------------------------------------------------------
-- RANK VISIBILITY SYSTEM
----------------------------------------------------------------

-- Only these flairs display a rank
local VisibleRankFlairs = {
	Developer = true, -- LEAD DEV ONLY RIGHT NOW
}


local function updateRankVisibility(rank, flair)
	if not rank then return end

	rank.Visible = VisibleRankFlairs[flair] == true
end


----------------------------------------------------------------
-- FONT SYSTEM
----------------------------------------------------------------

-- Default font for everything
local DefaultFlairFont = Font.new(
	"rbxasset://fonts/families/Montserrat.json",
	Enum.FontWeight.SemiBold,
	Enum.FontStyle.Normal
)


-- Only these flairs override the default font
local CustomFlairFonts = {

	Developer = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),
	
	HiddenWave = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),

	Hallow26 = Font.new(
		"rbxasset://fonts/families/Balthazar.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),

	Retro = Enum.Font.Arcade,


	Noobicus = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),
	
	Sunset = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),
	
	Midnight = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),
	
	Lava = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),
	
	Electric = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),
	
	Botanical = Font.new(
		"rbxasset://fonts/families/Kalam.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),

	Frozen = Font.new(
		"rbxasset://fonts/families/Comic.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),

	Doombringer = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),


	Swordmaster = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),


	Fallen = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),


	Outlaw = Enum.Font.Fantasy,


	QATESTER = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),


	EarlyTester = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),


	Colon3 = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),


	COMMANDER = Enum.Font.Kalam,


	HARDCORE = Enum.Font.Arcade,


	King = Font.new(
		"rbxasset://fonts/families/Montserrat.json",
		Enum.FontWeight.SemiBold,
		Enum.FontStyle.Normal
	),
}

----------------------------------------------------------------
-- STROKE COLOR SYSTEM
----------------------------------------------------------------

local DefaultStrokeColor = Color3.fromRGB(0,0,0)


local CustomStrokeColors = {

	Developer = Color3.fromRGB(29, 0, 43),
	
	HiddenWave = Color3.fromRGB(29, 0, 43),

	QATESTER = Color3.fromRGB(29, 0, 43),

	Noobicus = Color3.fromRGB(68, 68, 68),
	
	Sunset = Color3.fromRGB(66, 22, 66),
	
	Midnight = Color3.fromRGB(42,0,126),
	
	Lava = Color3.fromRGB(42,0,126),
	
	Botanical = Color3.fromRGB(0,47,0),
	
	Frozen = Color3.fromRGB(0,74,111),
	
	Electric = Color3.fromRGB(44,44,0),

	Doombringer = Color3.fromRGB(86, 0, 0),

	Swordmaster = Color3.fromRGB(73, 0, 109),
	
	Gunslinger = Color3.fromRGB(52,35,0),

	Fallen = Color3.fromRGB(0,0,127),

	Outlaw = Color3.fromRGB(77,51,0),

	COMMANDER = Color3.fromRGB(0,0,166),

	HARDCORE = Color3.fromRGB(33,0,0),

	Patriotic = Color3.fromRGB(70,0,0),
	
	EarlyTester = Color3.fromRGB(0,0,0),
	
	Hallow26 = Color3.fromRGB(52, 35, 0),

	Colon3 = Color3.fromRGB(91,61,0),
}

----------------------------------------------------------------
-- RANK STYLE SYSTEM
----------------------------------------------------------------

local RankStyles = {

	Developer = {
		Text = "< Developer >",

		Font = Font.new(
			"rbxasset://fonts/families/Montserrat.json",
			Enum.FontWeight.Medium,
			Enum.FontStyle.Normal
		),

		TextColor = Color3.fromRGB(255,255,255),

		Gradient = "Developer",

		StrokeColor = Color3.fromRGB(0, 0, 0),
	},
	
	Hallow26 = {
		Text = "< Hallow Slayer >",

		Font = Font.new(
			"rbxasset://fonts/families/Balthazar.json",
			Enum.FontWeight.Medium,
			Enum.FontStyle.Normal
		),

		TextColor = Color3.fromRGB(255,255,255),

		Gradient = "Hallow26",

		StrokeColor = Color3.fromRGB(52, 35, 0),
	},
	
	HiddenWave = {
		Text = "< ??? >",

		Font = Font.new(
			"rbxasset://fonts/families/Montserrat.json",
			Enum.FontWeight.Medium,
			Enum.FontStyle.Normal
		),

		TextColor = Color3.fromRGB(255,255,255),

		Gradient = "HiddenWave",

		StrokeColor = Color3.fromRGB(0, 0, 0),
	},
	
	EarlyTester = {
		Text = "< Early Beta >",

		Font = Font.new(
			"rbxasset://fonts/families/Montserrat.json",
			Enum.FontWeight.Medium,
			Enum.FontStyle.Normal
		),

		TextColor = Color3.fromRGB(255,255,255),

		Gradient = "EarlyTester",

		StrokeColor = Color3.fromRGB(0, 0, 0),
	},
	
	Retro = {
		Text = "< Retro Player >",

		Font = Enum.Font.Arcade,

		TextColor = Color3.fromRGB(255,255,255),

		Gradient = "Retro",

		StrokeColor = Color3.fromRGB(0, 0, 0),
	},


	QATESTER = {
		Text = "< QA-Tester >",

		Font = Font.new(
			"rbxasset://fonts/families/Montserrat.json",
			Enum.FontWeight.SemiBold,
			Enum.FontStyle.Normal
		),

		TextColor = Color3.fromRGB(170,255,255),

		Gradient = "QATESTER",

		StrokeColor = Color3.fromRGB(35,52,52),
	},
	
	Colon3 = {
		Text = ":3",

		Font = Font.new(
			"rbxasset://fonts/families/Montserrat.json",
			Enum.FontWeight.SemiBold,
			Enum.FontStyle.Normal
		),

		TextColor = Color3.fromRGB(255, 255, 255),

		Gradient = "Colon3",

		StrokeColor = Color3.fromRGB(90, 60, 0),
	},


	King = {
		Text = "KING OF PVP",

		Font = Font.new(
			"rbxasset://fonts/families/FredokaOne.json",
			Enum.FontWeight.Bold,
			Enum.FontStyle.Normal
		),

		TextColor = Color3.fromRGB(255,215,0),

		Gradient = "King",

		StrokeColor = Color3.fromRGB(90,60,0),
	},
}

local function applyStrokeColor(object, flair)

	local stroke = object:FindFirstChild("UIStroke")

	if not stroke then
		return
	end


	stroke.Color =
		CustomStrokeColors[flair]
		or DefaultStrokeColor
end

local function applyFlairFont(object, flair)

	local font = CustomFlairFonts[flair]

	if not font then
		object.FontFace = Font.new(
			"rbxasset://fonts/families/Montserrat.json",
			Enum.FontWeight.SemiBold,
			Enum.FontStyle.Normal
		)

		return
	end


	if typeof(font) == "Font" then
		object.FontFace = font
	else
		object.Font = font
	end
end


local function applyRankStyle(rank, flair)

	local style = RankStyles[flair]

	if not style then
		return
	end


	rank.Visible = true

	rank.Text = style.Text


	-- Font support (FontFace + Enum.Font)
	if typeof(style.Font) == "Font" then
		rank.FontFace = style.Font
	else
		rank.Font = style.Font
	end


	rank.TextColor3 = style.TextColor



	-- Stroke
	local stroke = rank:FindFirstChild("UIStroke")

	if stroke then

		stroke.Color = style.StrokeColor


		-- Disable old gradients
		for _,obj in ipairs(stroke:GetChildren()) do
			if obj:IsA("UIGradient") then
				obj.Enabled = false
			end
		end


		-- Enable stroke gradient
		if style.Gradient then

			local strokeGradient =
				stroke:FindFirstChild(style.Gradient)

			if strokeGradient then
				strokeGradient.Enabled = true
			end
		end
	end



	-- Enable text gradient
	if style.Gradient then

		-- turn off old gradients first
		for _,obj in ipairs(rank:GetChildren()) do
			if obj:IsA("UIGradient") then
				obj.Enabled = false
			end
		end


		local gradient =
			rank:FindFirstChild(style.Gradient)


		if gradient then
			gradient.Enabled = true
		end
	end
end
----------------------------------------------------------------
-- UI REFERENCES
----------------------------------------------------------------

local function getUI(plr)
	local ui = PlayerUI[plr]

	if not ui then
		return
	end

	if not ui.rank or not ui.rank:IsDescendantOf(game) then
		return
	end

	return ui
end



----------------------------------------------------------------
-- CROWN CLEANUP
----------------------------------------------------------------

local function removeCrownFromCharacter(plr)
	local char = plr.Character
	if not char then return end

	local head = char:FindFirstChild("Head")
	if not head then return end


	local existing = head:FindFirstChild("Crown")

	if existing then
		existing:Destroy()
	end
end



----------------------------------------------------------------
-- DISPLAY NAME GRADIENT SYSTEM
----------------------------------------------------------------

local function resetDisplayNameGradients(dn)
	if not dn then return end


	for _, obj in ipairs(dn:GetChildren()) do
		if obj:IsA("UIGradient") then
			obj.Enabled = false
		end
	end


	local stroke = dn:FindFirstChild("UIStroke")

	if stroke then
		for _, obj in ipairs(stroke:GetChildren()) do
			if obj:IsA("UIGradient") then
				obj.Enabled = false
			end
		end
	end
end



local function applyDisplayNameGradient(dn, flair)
	if not dn then return end


	resetDisplayNameGradients(dn)


	local gradient = dn:FindFirstChild(flair)

	if gradient and gradient:IsA("UIGradient") then
		gradient.Enabled = true
	end



	local stroke = dn:FindFirstChild("UIStroke")

	if stroke then
		local strokeGradient = stroke:FindFirstChild(flair)

		if strokeGradient and strokeGradient:IsA("UIGradient") then
			strokeGradient.Enabled = true
		end
	end
end



----------------------------------------------------------------
-- OLD RANK GRADIENT RESET (kept for compatibility)
----------------------------------------------------------------

local function resetRankGradients(rank)
	if not rank then return end


	for _, child in ipairs(rank:GetChildren()) do
		if child:IsA("UIGradient") then
			child.Enabled = false
		end
	end


	local stroke = rank:FindFirstChild("OrignialUIStroke")

	if stroke then
		for _, child in ipairs(stroke:GetChildren()) do
			if child:IsA("UIGradient") then
				child.Enabled = false
			end
		end
	end
end



----------------------------------------------------------------
-- PARTICLE HELPERS
----------------------------------------------------------------

local function getParticlesFolderFromRank(rank)
	local root = rank
		and rank.Parent
		and rank.Parent.Parent

	if not root then
		return
	end


	return root:FindFirstChild("Particles")
end



local function resetRankVFX(rank)
	local particles = getParticlesFolderFromRank(rank)

	if not particles then
		return
	end


	for _, obj in ipairs(particles:GetDescendants()) do
		local class = obj.ClassName

		if class == "ParticleEmitter"
			or class == "Beam"
			or class == "Trail" then

			obj.Enabled = false
		end
	end
end

----------------------------------------------------------------
-- PARTICLE APPLY
----------------------------------------------------------------

local function applyRankVFX(rank, flair)
	local particles = getParticlesFolderFromRank(rank)

	if not particles then
		return
	end


	for _, obj in ipairs(particles:GetDescendants()) do
		local class = obj.ClassName

		if obj.Name == flair
			and (class == "ParticleEmitter"
				or class == "Beam"
				or class == "Trail") then

			obj.Enabled = true
		end
	end


	local group = particles:FindFirstChild(flair)

	if group then
		for _, obj in ipairs(group:GetDescendants()) do
			local class = obj.ClassName

			if class == "ParticleEmitter"
				or class == "Beam"
				or class == "Trail" then

				obj.Enabled = true
			end
		end
	end
end



----------------------------------------------------------------
-- HARDCORE DISPLAY NAME EFFECTS
----------------------------------------------------------------

local function setNameHardcoreGradient(dn, enabled)

	if not dn then
		return
	end


	local stroke = dn:FindFirstChild("UIStroke")

	if stroke then
		local gradient = stroke:FindFirstChild("UIGradient")
		local defaultColor = stroke:FindFirstChild("DefaultColor")


		if gradient then
			gradient.Enabled = enabled
		end


		if enabled then
			stroke.Color = Color3.fromRGB(255,255,255)

		elseif defaultColor
			and defaultColor:IsA("Color3Value") then

			stroke.Color = defaultColor.Value
		end
	end



	local hardcore = dn:FindFirstChild("HardcoreGradient")

	if hardcore then
		hardcore.Enabled = enabled
	end
end



local function resetHardcoreVisuals(rank, dn)

	-- Rank cleanup (old compatibility)
	if rank then
		local stroke = rank:FindFirstChild("OrignialUIStroke")

		if stroke then
			local hc = stroke:FindFirstChild("Hardcore")

			if hc then
				hc.Enabled = false
			end
		end


		local hc2 = rank:FindFirstChild("Hardcore")

		if hc2 then
			hc2.Enabled = false
		end
	end


	-- Display name cleanup
	setNameHardcoreGradient(dn,false)
end



local function applyHardcoreVisuals(rank,dn)

	if rank then

		local stroke = rank:FindFirstChild("OrignialUIStroke")

		if stroke then
			local hc = stroke:FindFirstChild("Hardcore")

			if hc then
				hc.Enabled = true
			end
		end


		local hc2 = rank:FindFirstChild("Hardcore")

		if hc2 then
			hc2.Enabled = true
		end
	end


	if rank then
		rank.Text = "HARDCORE"
	end


	setNameHardcoreGradient(dn,true)
end



----------------------------------------------------------------
-- OWNER PARTICLES
----------------------------------------------------------------

local OWNER_PARTICLES_TAG = "OwnerHardcoreParticles"



local function clearOwnerHardcoreParticles(plr)

	local char = plr.Character

	if not char then
		return
	end


	local hrp = char:FindFirstChild("HumanoidRootPart")

	if not hrp then
		return
	end


	for _,obj in ipairs(hrp:GetChildren()) do

		if obj.Name == OWNER_PARTICLES_TAG then
			obj:Destroy()
		end
	end
end




local function setOwnerHardcoreParticles(plr,enabled)

	clearOwnerHardcoreParticles(plr)


	if not enabled then
		return
	end



	local char = plr.Character

	if not char then
		return
	end



	local hrp = char:FindFirstChild("HumanoidRootPart")

	if not hrp then
		return
	end



	local ownerFlairs = ReplicatedStorage:FindFirstChild("OwnerFlairs")

	if not ownerFlairs then
		return
	end



	local center = ownerFlairs:FindFirstChild("OwnerCenter")
	local torso = ownerFlairs:FindFirstChild("Torso")


	if not center or not torso then
		return
	end



	local folder = Instance.new("Folder")
	folder.Name = OWNER_PARTICLES_TAG
	folder.Parent = hrp



	local centerClone = center:Clone()
	centerClone.Parent = folder



	local torsoClone = torso:Clone()

	for _,obj in ipairs(torsoClone:GetChildren()) do
		obj.Parent = folder
	end


	torsoClone:Destroy()
end



----------------------------------------------------------------
-- HARDCORE OWNERSHIP CHECK
----------------------------------------------------------------

local function playerOwnsHardcore(plr,data)

	if not data
		or not data.OwnedTagFlairs then

		return false
	end



	for _,flair in ipairs(data.OwnedTagFlairs) do

		if flair == "Hardcore" then
			return true
		end
	end


	return false
end



----------------------------------------------------------------
-- KING CROWN SYSTEM
----------------------------------------------------------------

local function spawnKingCrown(plr)

	local ui = getUI(plr)


	if ui then
		ui.crownLoopId = (ui.crownLoopId or 0)+1
	end


	local loopId = ui and ui.crownLoopId or 0



	local char = plr.Character

	if not char then
		return
	end



	local head = char:FindFirstChild("Head")
		or char:WaitForChild("Head",5)


	if not head then
		return
	end



	local old = head:FindFirstChild("Crown")

	if old then
		old:Destroy()
	end



	local clone = crown:Clone()

	clone.Name="Crown"
	clone.Parent=head

	clone.Anchored=true
	clone.CanCollide=false
	clone.CanQuery=false



	local height = 3
	local speed = 2
	local bob = .25


	task.spawn(function()

		local t=0


		while clone.Parent==head do

			local current = getUI(plr)

			if current
				and current.crownLoopId ~= loopId then

				break
			end



			t += 1/60


			clone.CFrame =
				head.CFrame
				* CFrame.new(
					0,
					height + math.sin(t*speed)*bob,
					0
				)


			task.wait(1/60)
		end



		if clone then
			clone:Destroy()
		end
	end)
end

----------------------------------------------------------------
-- APPLY FLAIR
----------------------------------------------------------------

local function applyFlair(plr, flair, data)

	local ui = getUI(plr)

	if not ui or not data then
		return
	end


	local rank = ui.rank
	local dn = ui.dn



	local ownsHardcore = playerOwnsHardcore(plr,data)



	------------------------------------------------------------
	-- RESET OLD VISUALS
	------------------------------------------------------------

	if flair ~= "King" then
		removeCrownFromCharacter(plr)
	end


	setOwnerHardcoreParticles(
		plr,
		flair == "Hardcore" and ownsHardcore
	)



	resetHardcoreVisuals(rank,dn)
	resetRankGradients(rank)
	resetRankVFX(rank)
	resetDisplayNameGradients(dn)



	------------------------------------------------------------
	-- DEFAULT SETTINGS
	------------------------------------------------------------

	rank.Text = ""
	dn.TextColor3 = Color3.fromRGB(255,255,255)


	applyFlairFont(rank,flair)
	applyFlairFont(dn,flair)
	applyStrokeColor(dn,flair)



	updateRankVisibility(rank,flair)
	applyRankStyle(rank,flair)



	------------------------------------------------------------
	-- DISPLAY NAME GRADIENTS
	------------------------------------------------------------

	if flair ~= "Default" then
		applyDisplayNameGradient(dn,flair)
	end



	------------------------------------------------------------
	-- PARTICLES
	------------------------------------------------------------

	applyRankVFX(rank,flair)



	------------------------------------------------------------
	-- FLAIR SPECIFIC LOGIC
	------------------------------------------------------------


	if flair == "Default" then

		rank.Text = ""


	elseif flair == "Retro" then
		rank.Text = "< Retro Player >"
	elseif flair == "Developer" then

		rank.Text = "< Developer >"
	elseif flair == "Hallow26" then

		rank.Text = "< Hallow Slayer >"
		
	elseif flair == "HiddenWave" then

		rank.Text = "< ??? >"

	elseif flair == "QATESTER" then

		rank.Text = "< QA-Tester >"

	elseif flair == "Colon3" then

		rank.Text = ":3"

	elseif flair == "EarlyTester" then

		rank.Text = "< Early Beta >"



	elseif flair == "Noobicus" then

		rank.Text="NOOBICUS"



	elseif flair == "Doombringer" then

		rank.Text="DOOMBRINGER"



	elseif flair == "Swordmaster" then

		rank.Text="SWORDMASTER"



	elseif flair == "Fallen" then

		rank.Text="DREADNOUGHT"



	elseif flair == "Outlaw" then

		rank.Text="GUNSLINGER"



	elseif flair == "Colon3" then

		rank.Text=":3"



	elseif flair == "COMMANDER" then

		rank.Text="COMMANDER"



	elseif flair == "HARDCORE" then

		rank.Text="HARDCORE"


	elseif flair == "Patriotic" then

		rank.Text="Patriotic"



	elseif flair == "King" then

		rank.Text="King of PVP"

		spawnKingCrown(plr)



	elseif flair == "ToxicInjection" then

		rank.Text="Toxic Injection"

	end

	-- Replicate only the selected cosmetic key; the Lobby client animates locally.
	local definition=NametagDefinitions[flair]
	for _,label in {dn,rank} do
		label:SetAttribute("LobbyNametagKey",flair)
		if definition and definition.Effect and label.Visible then
			CollectionService:AddTag(label,"LobbyNametagEffect")
		else
			CollectionService:RemoveTag(label,"LobbyNametagEffect")
		end
	end
end

----------------------------------------------------------------
-- UPDATE RANK TEXT
----------------------------------------------------------------

local function updateRankText(plr,newFlair)

	local PlayerDataModule = _G.ShopServer

	local data = PlayerDataModule.GetPlayerData(plr)

	if not data then
		return
	end


	applyFlair(
		plr,
		newFlair,
		data
	)
end



----------------------------------------------------------------
-- EQUIP FLAIR REMOTE
----------------------------------------------------------------

NametagEvent.OnServerEvent:Connect(function(plr,newFlair)

	local PlayerDataModule = _G.ShopServer

	local data =
		PlayerDataModule.GetPlayerData(plr)


	if not data then
		return
	end



	data.EquippedFlairs =
		newFlair or "Default"



	updateRankText(
		plr,
		data.EquippedFlairs
	)



	task.spawn(function()

		PlayerDataModule.SavePlayerData(plr)

	end)
end)



----------------------------------------------------------------
-- PLAYER JOIN / NAMETAG CREATION
----------------------------------------------------------------

Players.PlayerAdded:Connect(function(plr)


	plr.CharacterAdded:Connect(function(char)


		task.wait(.1)



		local PlayerDataModule = _G.ShopServer


		local data



		for i = 1,60 do

			data =
				PlayerDataModule.GetPlayerData(plr)


			if data
				and data.EquippedFlairs ~= nil
				and data.Level ~= nil then

				break
			end


			task.wait(.05)
		end



		if not data then
			return
		end



		--------------------------------------------------------
		-- REMOVE OLD GUI
		--------------------------------------------------------

		local old = PlayerUI[plr]


		if old
			and old.gui
			and old.gui.Parent then

			old.gui:Destroy()
		end



		--------------------------------------------------------
		-- CREATE NEW GUI
		--------------------------------------------------------

		local newGui =
			template.TitlesAtt:Clone()



		local titlesGui =
			newGui:WaitForChild("TitlesGui")



		local rank =
			titlesGui:WaitForChild("Rank")



		local level =
			titlesGui:WaitForChild("Level")



		local dn =
			titlesGui:WaitForChild("DisplayName")



		level.Text =
			"Level "..tostring(data.Level)



		dn.Text =
			string.upper(plr.DisplayName)



		local hrp =
			char:FindFirstChild("HumanoidRootPart")
			or char:WaitForChild(
				"HumanoidRootPart",
				5
			)



		if not hrp then
			return
		end



		newGui.Parent = hrp



		PlayerUI[plr] = {

			gui = newGui,

			root = newGui,

			rank = rank,

			level = level,

			dn = dn,

			crownLoopId = 0,
		}



		--------------------------------------------------------
		-- INITIAL RESET
		--------------------------------------------------------

		resetHardcoreVisuals(rank,dn)

		resetRankGradients(rank)

		resetRankVFX(rank)

		resetDisplayNameGradients(dn)



		--------------------------------------------------------
		-- APPLY SAVED FLAIR
		--------------------------------------------------------

		local flair =
			tostring(
				data.EquippedFlairs
				or "Default"
			)



		applyFlair(
			plr,
			flair,
			data
		)

	end)
end)



----------------------------------------------------------------
-- PLAYER CLEANUP
----------------------------------------------------------------

Players.PlayerRemoving:Connect(function(plr)


	clearOwnerHardcoreParticles(plr)



	local ui = PlayerUI[plr]


	if ui
		and ui.gui
		and ui.gui.Parent then

		ui.gui:Destroy()
	end



	PlayerUI[plr] = nil

end)
