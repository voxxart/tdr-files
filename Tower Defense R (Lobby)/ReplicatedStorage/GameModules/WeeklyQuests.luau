-- Starter quest pool; tune goals and rewards here. RequiredTowers filters eligibility.
return {
 Victories={QuestRequirement="Win matches",Difficulty="Average",Progress={Stat="Wins",Goal=7},Rewards={"Coins","Gems"},RewardInputs={700,70}},
 Enemies={QuestRequirement="Defeat enemies",Difficulty="Easy",Progress={Stat="Kills",Goal=700},Rewards={"Coins","Gems"},RewardInputs={700,70}},
 Play={QuestRequirement="Play minutes",Difficulty="Easy",Progress={Stat="Playtime",Goal=105},Rewards={"Coins","Gems"},RewardInputs={700,70}},
 Easy={QuestRequirement="Win Easy matches",Difficulty="Easy",Progress={Stat="EasyWins",Goal=7},Rewards={"Coins","Gems"},RewardInputs={700,70}},
 Normal={QuestRequirement="Win Normal matches",Difficulty="Average",Progress={Stat="NormalWins",Goal=7},Rewards={"Coins","Gems"},RewardInputs={700,70}},
 Hard={QuestRequirement="Win Hard matches",Difficulty="Hard",Progress={Stat="HardWins",Goal=7},Rewards={"Coins","Gems"},RewardInputs={700,70}},
}
