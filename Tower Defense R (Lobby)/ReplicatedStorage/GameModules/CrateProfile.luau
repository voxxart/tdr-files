-- Shared by both places: stale profile saves must preserve committed crate grants.
local Profile = {}

function Profile.Copy(value)
	if type(value) ~= 'table' then return value end
	local copy = {}
	for key, item in value do copy[key] = Profile.Copy(item) end
	return copy
end

function Profile.UnionSkins(data, skins)
	data.OwnedSkins = data.OwnedSkins or {}
	local seen = {}
	for _, skin in data.OwnedSkins do seen[skin] = true end
	for _, skin in skins or {} do
		if type(skin) == 'string' and not seen[skin] then
			seen[skin] = true
			table.insert(data.OwnedSkins, skin)
		end
	end
end

function Profile.Sync(data, stored)
	if type(stored) ~= 'table' then return data end
	Profile.UnionSkins(data, stored.OwnedSkins)
	-- Receipts carry their currency deltas so a stale save cannot erase a paid grant.
	local receipts = data.DeveloperProductReceipts or {}
	for id, receipt in stored.DeveloperProductReceipts or {} do
		if not receipts[id] then
			for field, amount in type(receipt) == 'table' and receipt.Grants or {} do
				if (field == 'Coins' or field == 'Gems') and type(amount) == 'number' then
					data[field] = (data[field] or 0) + amount
				end
			end
			receipts[id] = Profile.Copy(receipt)
		end
	end
	data.DeveloperProductReceipts = receipts
	if (stored.CrateVersion or 0) >= (data.CrateVersion or 0) then
		data.CrateVersion = stored.CrateVersion or 0
		data.CrateInventory = Profile.Copy(stored.CrateInventory or {})
		data.CrateOpenReceipts = Profile.Copy(stored.CrateOpenReceipts or {})
	end
	return data
end

function Profile.MergeForSave(data, stored)
	local result = Profile.Sync(Profile.Copy(data), stored)
	-- Lobby holds this legacy field as a set; Roblox stores its numeric array.
	local raw = result.CollectedBattlePassRewards2
	if type(raw) == 'table' then
		local set = false
		for _, value in raw do if type(value) == 'boolean' then set = true;break end end
		if set then
			local array = {}
			for level, claimed in raw do if claimed and type(level) == 'number' then table.insert(array, level) end end
			table.sort(array);result.CollectedBattlePassRewards2 = array
		end
	end
	return result
end

return Profile
