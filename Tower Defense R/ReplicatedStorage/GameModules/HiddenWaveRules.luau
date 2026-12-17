-- Shared server/client constants keep the secret-wave rewards and display aligned.
local Rules = {
	Mode = 'Hard', Map = 'Valley', UnlockWave = 32, Wave = 33,
	TimeLimit = 16 * 60, PromptWindow = 40, StatueCost = 100000,
	CashPool = 1500000, Duration = 100 * 60,
	BonusCoins = 400, BonusGems = 200,
	Enemy = 'DOOM MK.X', BadgeId = 1983420229696714,
}

function Rules.Eligible(mode, map, lastLife, wave, seconds)
	return mode == Rules.Mode and map == Rules.Map and lastLife == true
		and wave == Rules.UnlockWave and type(seconds) == 'number' and seconds >= 0 and seconds < Rules.TimeLimit
end

function Rules.RewardWave(wave, started, victory)
	if started and not victory and wave == Rules.Wave then return Rules.UnlockWave end
	return wave
end

function Rules.VictoryBonus(won, victory, multiplier)
	if not won or not victory then return 0, 0 end
	-- This is an additional flat reward; reduced-reward runs still reduce it.
	local scale = math.clamp(multiplier or 1, 0, 1)
	return math.round(Rules.BonusCoins * scale), math.round(Rules.BonusGems * scale)
end

return Rules
