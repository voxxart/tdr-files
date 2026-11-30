# Batch 62: personal daily/weekly quests and lifetime achievements

## Install in BOTH places (Lobby and match)

Add these **ModuleScripts** in `ReplicatedStorage.GameModules` from the corresponding repository folder:

- `QuestClock`
- `QuestEngine`
- `DailyQuests`
- `WeeklyQuests`
- `AchievementData`

Keep these five modules identical between places. Both places already use `OfficialTDRGameData`; the ledger is a new `QuestLedger` field within that same profile, not another datastore.

## Lobby only

- **Update Script:** `ServerScriptService.ShopServer`
- **Add Folder:** `ServerScriptService.QuestSystem`
- **Add ModuleScript:** `ServerScriptService.QuestSystem.Service`
- **Add LocalScript:** `QuestMenu` directly inside the normal ScreenGui containing `QuestMenu` (repository: `StarterGui/MainGUI (THIS IS A SCREENGUI)/QuestMenu.client.luau`). The ScreenGui may be called GUI or MainGUI; the script uses its ancestor.

The service automatically creates `QuestRequest` (**RemoteFunction**) and `QuestState` (**RemoteEvent**) directly in ReplicatedStorage. Retire the old pasted client's `StandardQuests()` function, calls, and StandardProgression button connection. Keep its unrelated tower/flair/golden quest logic if still needed. The old `AwardStandardQuest` remote is now handled by the new service: arbitrary client reward lists are ignored and server achievement definitions/progress are mandatory.

Existing menu-opening code should set `GUI.QuestMenu.Visible=true`. Every opening returns to Daily/Weekly. `QuestMenu.Quests` is the Daily-page button (or contains a direct `Button`); `QuestMenu.AchievementsButton` opens achievements; `QuestMenu.Close` closes the menu.

UI expected:

```text
QuestMenu
  Quests                         -- GuiButton, or container with Button
    Daily                        -- daily/weekly content container
      Template                   -- quest card, initially hidden
    Weekly                       -- optional separate weekly container + Template
  AchievementsButton             -- GuiButton or button wrapper
  Achievements                   -- content container
    Template                     -- achievement card, initially hidden
  Close                          -- GuiButton or button wrapper
```

The quest Template may instead be directly under Quests, matching the first screenshot. Without a separate Weekly container, weekly cards appear alongside daily cards and their titles are prefixed Weekly. Templates use the names supplied in the screenshots: Quest/QuestName, Rewards, Claim, Completed, Difficulty.One/Two/Three, BackGround.ProgressBar/Exp/Exp1. Reward amounts use a child named Amount when present, otherwise the first TextLabel in the reward frame. Daily/weekly difficulty gradients live under UIStroke and UIShadow (or Shadow), and are named Easy/Average/Hard/Ultra. Completed is hidden until a successful claim. The claim pulse uses a UIScale and stops after claiming or closing the menu.

## Match only

- **Update Script:** `ServerScriptService.Datastore`

This initializes assignments on profile load and rolls expired assignments before applying match results. Existing authoritative saved stats (Wins, mode wins, Kills, Playtime, Level) drive progress; a match's stats count when that result is credited. No per-enemy quest remotes, frame loops, or datastore writes are added. Match-end saves include the ledger. Lobby disconnect saves carry the assigned baselines into the match.

## Definitions

The supplied daily/weekly pools are starter balance values: six choices based on wins, kills and playtime. Three unique eligible daily quests and one eligible weekly quest are selected. Edit these pools before release to set your desired goals, descriptions and rewards.

```luau
return {
  OperatorWins = {
    QuestRequirement = "Win matches after unlocking Operator",
    Difficulty = "Hard",
    RequiredTowers = {"Operator"}, -- all must be owned when assigned
    MinLevel = 10, -- optional
    Progress = {Stat = "Wins", Goal = 2},
    Rewards = {"Coins", "Gems"},
    RewardInputs = {300, 50},
  },
}
```

`QuestRequirement` is display text; `Progress.Stat` is the authoritative numeric saved-data key (dot paths supported) and `Goal` is positive. Ownership gating does not mean the tower was deployed: tower-specific actions need a corresponding authoritative saved counter before using that counter in a definition. Daily/weekly progress subtracts the stat value at assignment. Achievements use lifetime totals, numeric Difficulty 1–3, and the same reward fields. Supported reward types are Coins, Gems, Exp, Shards, EventCurrency, Pumpkins, CandyCanes, Skin, and Tower. Skin/Tower inputs are exact unlock names; numeric rewards must be nonnegative finite numbers. Clients supply only quest kind, ID and period, never amounts or progress.

All 20 StandardQuest IDs and rewards from the pasted script are preserved in AchievementData. Existing CompletedStandardQuests entries migrate as already claimed. Difficulty stars were assigned starter ratings and may be edited independently of goals/rewards. Do not rename IDs after release unless you intend a new claimable achievement.

## Reset, persistence and performance

Daily resets at **7 PM Eastern**, following daylight saving time. Weekly resets at **7 PM Eastern Sunday**. Choices are deterministic per user/period and saved with the profile, so reopening/rejoining cannot reroll them. Different players can occasionally draw the same set; uniqueness across all players is not guaranteed by a finite quest pool. Definitions must contain at least three eligible daily quests and one eligible weekly quest; otherwise only the available eligible choices can be assigned.

Missing ledgers are created on profile load. First assignment sets baselines at that moment; activity before installation is not retroactively credited to daily/weekly quests. Lifetime achievements do count existing totals. Unclaimed expired quests are replaced and stale claim requests are rejected. Reset checks use authoritative server time, including while the menu is open. Open clients get updates every five seconds; closed clients unsubscribe. Polling reads the loaded profile, not the datastore. Claims mutate reward and claim state together and save them in one profile save; pending failed saves can be retried without granting twice. Existing profile persistence remains in use; this does not add a new cross-server session-locking system.

## Verify in Studio

Use an existing profile with a claimed StandardQuest; check it stays claimed. Verify three daily/one weekly cards, ownership filters, both pages, small-number progress versus percentage for goals >=100, difficulty gradients/stars, reward frames, and no claim until complete. Complete and claim once, check balances, pulse cleanup and Completed overlay, then rejoin. Test reset boundaries using QuestClock tests, and install the match scripts before testing a full lobby→match→lobby progression cycle.

## Confirmed daily/weekly card hierarchy

Both daily and weekly cards now clone `QuestMenu.Quests.Daily.Quests.Template` and are parented directly into `QuestMenu.Quests.Daily.Quests`. Daily cards receive LayoutOrder 1–3; the weekly card always receives LayoutOrder 4. Set that container's UIGridLayout.SortOrder to LayoutOrder. Achievements continue using their existing separate template. Update only the Lobby QuestMenu LocalScript for this hierarchy correction.

## QuestButton and reset countdown follow-up

Update only the Lobby `QuestMenu` **LocalScript**. `QuestMenu.QuestButton` now selects Daily/Weekly (the Quests container is no longer treated as the tab button). Daily card Title displays HH:MM:SS; weekly Title displays DD:HH:MM:SS, replacing the Daily/Weekly title prefix. Both use the authoritative reset timestamps already in the server snapshot and GetServerTimeNow, with zero padding and no negative countdown. One shared worker updates these labels once per second only while the Daily/Weekly page is visible; no additional remote calls or per-card timers are created. The worker is cancelled on script destruction. No game-place or server changes are needed.
