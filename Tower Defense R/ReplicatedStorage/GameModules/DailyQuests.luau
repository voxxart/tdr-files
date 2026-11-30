-- Starter quest pool; tune goals and rewards here. RequiredTowers filters eligibility.
return {
 Victories={QuestRequirement="Win matches",Difficulty="Average",Progress={Stat="Wins",Goal=1},Rewards={"Coins","Gems"},RewardInputs={100,10}},
 Enemies={QuestRequirement="Defeat enemies",Difficulty="Easy",Progress={Stat="Kills",Goal=100},Rewards={"Coins","Gems"},RewardInputs={100,10}},
 Play={QuestRequirement="Play minutes",Difficulty="Easy",Progress={Stat="Playtime",Goal=15},Rewards={"Coins","Gems"},RewardInputs={100,10}},
 Easy={QuestRequirement="Win Easy matches",Difficulty="Easy",Progress={Stat="EasyWins",Goal=1},Rewards={"Coins","Gems"},RewardInputs={100,10}},
 Normal={QuestRequirement="Win Normal matches",Difficulty="Average",Progress={Stat="NormalWins",Goal=1},Rewards={"Coins","Gems"},RewardInputs={100,10}},
 Hard={QuestRequirement="Win Hard matches",Difficulty="Hard",Progress={Stat="HardWins",Goal=1},Rewards={"Coins","Gems"},RewardInputs={100,10}},
}
