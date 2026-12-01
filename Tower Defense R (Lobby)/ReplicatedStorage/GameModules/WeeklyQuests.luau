local Groups=require(script.Parent.QuestTowerGroups)
return {
	_Revision=2,
	WeeklyDamage={QuestRequirement="Deal 25,000,000 Damage in game",Difficulty="Hard",Progress={Stat="QuestStats.Damage",Goal=25000000},Rewards={"Coins","Gems"},RewardInputs={1000,150}},
	WeeklySpend={QuestRequirement="Spend $40,000,000 in game",Difficulty="Hard",Progress={Stat="QuestStats.Spent",Goal=40000000},Rewards={"Coins","Gems"},RewardInputs={1450,85}},
	Outskirts15={QuestRequirement="Triumph on Outskirts 15 Times",Difficulty="Ultra",Progress={Stat="QuestStats.OutskirtsWins",Goal=15},Rewards={"Coins","Gems"},RewardInputs={3500,300}},
	IntermediateHard={QuestRequirement="Beat Hard mode 3 times with Intermediate Towers Only",Difficulty="Ultra",Progress={Stat="QuestStats.IntermediateHard",Goal=3},Rewards={"Coins","Gems"},RewardInputs={5000,500},RequiredAnyTowers=Groups.Intermediate},
 NormalOneHP={QuestRequirement="Triumph Normal mode while being at 1 HP without modifiers",Difficulty="Hard",Progress={Stat="QuestStats.NormalOneHP",Goal=1},Rewards={"Coins","Gems"},RewardInputs={6000,700}},
 Boss30m={QuestRequirement="Deal 30,000,000 boss damage",Difficulty="Hard",Progress={Stat="QuestStats.BossDamage",Goal=30000000},Rewards={"Coins","Gems"},RewardInputs={4500,400}},
 Wins20={QuestRequirement="Triumph 20 times in any mode",Difficulty="Hard",Progress={Stat="Wins",Goal=20},Rewards={"Coins","Gems"},RewardInputs={2850,215}},
 BossFire10m={QuestRequirement="Deal 10,000,000 fire damage to bosses",Difficulty="Hard",Progress={Stat="QuestStats.BossFireDamage",Goal=10000000},Rewards={"Coins","Gems"},RewardInputs={2000,100}},
 BaseplateHard3={QuestRequirement="Triumph in Hard mode 3 times on the Baseplate map",Difficulty="Hard",Progress={Stat="QuestStats.BaseplateHard",Goal=3},Rewards={"Coins","Gems"},RewardInputs={5500,400}},
 EasyDeathWish={QuestRequirement="Triumph Easy mode with the Death Wish modifier",Difficulty="Hard",Progress={Stat="QuestStats.EasyDeathWish",Goal=1},Rewards={"Coins","Gems"},RewardInputs={6400,500}},
 Kills75000={QuestRequirement="Kill 75,000 Enemies",Difficulty="Hard",Progress={Stat="QuestStats.EnemyKills",Goal=75000},Rewards={"Coins","Gems"},RewardInputs={3100,350}},
 OutskirtsRestricted={QuestRequirement="Triumph Outskirts on Hard mode without support and eco towers",Difficulty="Hard",Progress={Stat="QuestStats.OutskirtsRestricted",Goal=1},Rewards={"Coins","Gems"},RewardInputs={6900,1000}},
 Economy10m={QuestRequirement="Earn $10,000,000 from eco towers",Difficulty="Hard",Progress={Stat="QuestStats.Economy",Goal=10000000},Rewards={"Coins","Gems"},RewardInputs={3000,125}},
 CoastLastLife={QuestRequirement="Triumph in Easy mode on Coast Line with the Last Life Modifier",Difficulty="Hard",Progress={Stat="QuestStats.CoastLastLife",Goal=1},Rewards={"Coins","Gems"},RewardInputs={4000,375}},
 BaseplateLastLife={QuestRequirement="Triumph in Hard mode on Baseplate with the Last Life modifier",Difficulty="Hard",Progress={Stat="QuestStats.BaseplateLastLife",Goal=1},Rewards={"Coins","Gems"},RewardInputs={12500,2000}},
}
