local Contract={
	Unlock='Reaper', Reward='Reaper', Currency='Gems', Price=6500,
	Requirements={
		{Stat='Kills',Goal=3500000,Text='Kill 3,500,000 Enemies'},
		{Stat='HardWins',Goal=50,Text='Triumph Hard Mode 50 times'},
		{Stat='QuestStats.EasyDeathWish',Goal=1,Text='Triumph Easy Mode with the Death Wish Modifier Enabled'},
	},
	-- Preserve the existing earned Halloween unlock, verified on the server.
	LegacyBadges={1641598118264359,3022017267011238},
}

function Contract.Stat(data,path)
	local value=data
	for key in string.gmatch(path,'[^.]+') do value=if type(value)=='table' then value[key] else nil end
	value=tonumber(value)
	return if value and value==value and value>=0 and value<math.huge then value else 0
end

function Contract.Owned(data)
	return table.find(data.OwnedTowers or {},Contract.Reward)~=nil
end

function Contract.Unlocked(data)
	return Contract.Owned(data) or table.find(data.UnlockedQuests or {},Contract.Unlock)~=nil
		or table.find(data.OwnedQuests or {},Contract.Unlock)~=nil
end

function Contract.Complete(data)
	for _,requirement in Contract.Requirements do
		if Contract.Stat(data,requirement.Stat)<requirement.Goal then return false end
	end
	return true
end

return Contract
