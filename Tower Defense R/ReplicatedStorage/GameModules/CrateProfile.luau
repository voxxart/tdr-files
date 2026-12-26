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

local questCurrency={Coins=true,Gems=true,Exp=true,Shards=true,EventCurrency=true,Pumpkins=true,CandyCanes=true}
local function unionTowers(data,towers)
 data.OwnedTowers=data.OwnedTowers or {}
 for _,tower in towers or {} do if not table.find(data.OwnedTowers,tower) then table.insert(data.OwnedTowers,tower) end end
end
local function markClaimed(data,receipt)
 local ledger=data.QuestLedger
 if not ledger then return end
 if receipt.Kind=='Achievements' then
  ledger.Achievements=ledger.Achievements or {};ledger.Achievements[receipt.Id]=true
  data.CompletedStandardQuests=data.CompletedStandardQuests or {}
  if not table.find(data.CompletedStandardQuests,receipt.Id) then table.insert(data.CompletedStandardQuests,receipt.Id) end
 else
  local assignment=ledger[receipt.Kind]
  if assignment and assignment.Period==receipt.Period then
   for _,entry in assignment.Entries or {} do if entry.Id==receipt.Id then entry.Claimed=true end end
  end
 end
end
local function syncQuestCrates(data,stored)
 local receipts=data.QuestCrateReceipts or {}
 for key,receipt in stored.QuestCrateReceipts or {} do
  if not receipts[key] then
   for field,amount in receipt.Grants or {} do
    if questCurrency[field] then data[field]=(data[field] or 0)+amount end
   end
   Profile.UnionSkins(data,receipt.Skins);unionTowers(data,receipt.Towers)
  end
  receipts[key]=Profile.Copy(receipt)
  markClaimed(data,receipt)
 end
 if next(receipts) then data.QuestCrateReceipts=receipts end
 -- Keep an already saved assignment's bonus even after the sale pool changes.
 local weekly=data.QuestLedger and data.QuestLedger.Weekly
 local saved=stored.QuestLedger and stored.QuestLedger.Weekly
 if weekly and saved and weekly.Period==saved.Period and weekly.Revision==saved.Revision then
  for _,entry in weekly.Entries or {} do
   for _,previous in saved.Entries or {} do
    if entry.Id==previous.Id and previous.BonusCrateRolled then
     entry.BonusCrateRolled=true;entry.BonusCrate=previous.BonusCrate
    end
   end
  end
 end
end

function Profile.Sync(data, stored)
	if type(stored) ~= 'table' then return data end
	Profile.UnionSkins(data, stored.OwnedSkins)
	syncQuestCrates(data,stored)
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
	-- Earned crate events are applied to the latest stored stock, never a stale copy.
	-- UpdateAsync can repeat this merge without repeating a receipt's grant.
	local previous=type(stored)=='table' and stored.QuestCrateReceipts or {}
	for key,receipt in data.QuestCrateReceipts or {} do
		if not previous[key] then
			result.CrateInventory=result.CrateInventory or {}
			for _,grant in receipt.Crates do
				local stock=result.CrateInventory[grant.Id] or {Earned=0,Paid=0}
				stock.Earned=(stock.Earned or 0)+grant.Amount
				result.CrateInventory[grant.Id]=stock
			end
			result.CrateVersion=(result.CrateVersion or 0)+1
		end
	end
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
