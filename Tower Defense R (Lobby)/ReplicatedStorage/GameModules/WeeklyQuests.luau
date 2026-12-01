local Groups=require(script.Parent.QuestTowerGroups)
return {
	_Revision=2,
	WeeklyDamage={QuestRequirement="Deal 25,000,000 Damage in game",Difficulty="Hard",Progress={Stat="QuestStats.Damage",Goal=25000000},Rewards={"Coins","Gems"},RewardInputs={1000,150}},
	WeeklySpend={QuestRequirement="Spend $40,000,000 in game",Difficulty="Hard",Progress={Stat="QuestStats.Spent",Goal=40000000},Rewards={"Coins","Gems"},RewardInputs={1450,85}},
	Outskirts15={QuestRequirement="Triumph on Outskirts 15 Times",Difficulty="Ultra",Progress={Stat="QuestStats.OutskirtsWins",Goal=15},Rewards={"Coins","Gems"},RewardInputs={3500,300}},
	IntermediateHard={QuestRequirement="Beat Hard mode 3 times with Intermediate Towers Only",Difficulty="Ultra",Progress={Stat="QuestStats.IntermediateHard",Goal=3},Rewards={"Coins","Gems"},RewardInputs={5000,500},RequiredAnyTowers=Groups.Intermediate},
}
