-- Live catalog. Icons and prices are presentation only; the server chooses rewards.
-- Deluxe purchases stay disabled until a product ID is configured. No free test stock.
return {
	Hallow = {
		DisplayName = "Hallow",
		OnSale = true, -- Enables Robux sale (with a ProductId) and future weekly bonus selection.
		ModelName = "Hallow",
		Description = "Contains a selection of Hallow-themed tower skins.",
		IconID = "", -- optional crate thumbnail asset ID
		ProductId = 3752501192,
		PriceRobux = nil, -- optional display price; Roblox confirms the actual price
		LayoutOrder = 1,
		Rewards = {
			{Tower = "Trooper", Skin = "Ghost Trooper"},
			{Tower = "Knifer", Skin = "Hallow Knifer"},
			{Tower = "Demolitionist", Skin = "Ghost Demolitionist"},
			{Tower = "Mob Farm", Skin = "Graveyard Mob Farm"},
			{Tower = "Commander", Skin = "Statue Commander"},
			{Tower = "Medic", Skin = "Grave Digger Medic"},
		},
	},
	Deluxe = {
		DisplayName = "Deluxe",
		OnSale = false,
		ModelName = "Deluxe",
		Description = "Contains a selection of deluxe tower skins.",
		IconID = "",
		ProductId = 0,
		PriceRobux = nil,
		LayoutOrder = 2,
		Rewards = {
			{Tower = "Trooper", Skin = "Beach Trooper"},
			{Tower = "Flamethrower", Skin = "Beach Flamethrower"},
			{Tower = "Mob Farm", Skin = "Arcade Mob Farm"},
			{Tower = "Shocker", Skin = "Wizard Shocker"},
			{Tower = "Mortar", Skin = "Veteran Mortar"},
		},
	},
}
