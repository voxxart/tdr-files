local Groups=require(script.Parent.QuestTowerGroups)
return {
 _Revision=2,
 StarterNormal={QuestRequirement="Beat Normal Mode with only Starter towers",Difficulty="Easy",Progress={Stat="QuestStats.StarterNormal",Goal=1},Rewards={"Coins","Gems"},RewardInputs={150,0},RequiredAnyTowers=Groups.Starter},
 Spend100k={QuestRequirement="Spend $100,000 in a single Match",Difficulty="Easy",Progress={Stat="QuestStats.Spend100kMatches",Goal=1},Rewards={"Coins","Gems"},RewardInputs={100,0}},
 ReducedPlacement={QuestRequirement="Triumph Normal Mode or harder with Reduced Placement Modifier",Difficulty="Hard",Progress={Stat="QuestStats.ReducedPlacementWins",Goal=1},Rewards={"Coins","Gems"},RewardInputs={275,20}},
 CoopWin={QuestRequirement="Win on any mode with at least 1 other player",Difficulty="Easy",Progress={Stat="QuestStats.CoopWins",Goal=1},Rewards={"Coins","Gems"},RewardInputs={125,0}},
 MedievalOutskirts={QuestRequirement="Triumph on Medieval Outskirts 3 times",Difficulty="Average",Progress={Stat="QuestStats.MedievalOutskirtsWins",Goal=3},Rewards={"Coins","Gems"},RewardInputs={400,0}},
 SplashHard={QuestRequirement="Triumph Hard Mode with only Splash towers Equipped",Difficulty="Hard",Progress={Stat="QuestStats.SplashHard",Goal=1},Rewards={"Coins","Gems"},RewardInputs={450,0},RequiredAnyTowers=Groups.Splash},
 HardMap={QuestRequirement="Triumph on a Hard Difficulty Map 3 Times in Normal Mode or Harder",Difficulty="Hard",Progress={Stat="QuestStats.HardMapWins",Goal=3},Rewards={"Coins","Gems"},RewardInputs={500,40}},
 Economy125k={QuestRequirement="Earn 125,000 Cash from Eco Towers in One Match",Difficulty="Average",Progress={Stat="QuestStats.Economy125kMatches",Goal=1},Rewards={"Coins","Gems"},RewardInputs={200,10}},
 OperatorDamage={QuestRequirement="Deal 250,000 Damage with the Operator Tower",Difficulty="Average",Progress={Stat="QuestStats.OperatorDamage",Goal=250000},Rewards={"Coins","Gems"},RewardInputs={350,0},RequiredTowers={"Operator"}},
 ModifierWin={QuestRequirement="Triumph a match with any modifier active",Difficulty="Average",Progress={Stat="QuestStats.ModifierWins",Goal=1},Rewards={"Coins","Gems"},RewardInputs={240,0}},
 MillionDamage={QuestRequirement="Deal 1,000,000 Damage in Game",Difficulty="Hard",Progress={Stat="QuestStats.Damage",Goal=1000000},Rewards={"Coins","Gems"},RewardInputs={400,30}},
}
