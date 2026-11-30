# Batch 63: requested daily and weekly quests

The starter pools have been replaced by the exact 11 daily and 4 weekly quests/rewards supplied by the user. All definitions have Revision 2; existing starter assignments are replaced immediately on the next profile/menu refresh without touching claimed achievement history. Daily/weekly selection remains personal and ownership-filtered. Operator quests require Operator ownership; category-restricted quests require ownership of at least one qualifying tower.

## Both places

Update these **ModuleScripts** in `ReplicatedStorage.GameModules`:

- `DailyQuests`
- `WeeklyQuests`
- `QuestEngine`

Add **ModuleScript** `ReplicatedStorage.GameModules.QuestTowerGroups` in both places. Starter/Intermediate lists exactly match the current Lobby TowerShop.ShopLayout. Splash lists Demolitionist and Mortar, the towers with Splash at level zero in TowerData; gaining splash only at an upgrade does not qualify. Update the shared group module in both places if you later change tower classifications.

## Game only

- **Add ModuleScript:** `ServerScriptService.Simulation.QuestMetrics`
- **Update Script:** `ServerScriptService.Datastore`
- **Update ModuleScript:** `ServerScriptService.Main.Round`
- **Update ModuleScript:** `ServerScriptService.Main.TowerServer`
- **Update ModuleScript:** `ServerScriptService.TowerSystem.Supports.Farm`

## Tracking semantics

- Purchases, upgrades and the existing paid tower ability feed spending only after the server deducts the accepted cost. Selling/refunds do not erase spending. Rewards for merely having/spawning with cash do not count as spending.
- Farm support payouts feed economy income; kill cash, wave bonuses and refunds do not. The same Farm support handles authored economy towers using that behavior.
- Actual positive TotalDamage changes feed damage totals, including Operator separately. Tower sale disconnects the listener but preserves damage already earned; inherited damage on upgraded clones is not credited twice.
- Single-match spending/income thresholds increment a completed-match counter only if that match meets the entire threshold. Multiple smaller matches cannot be combined. Weekly spend/damage and daily damage are cumulative across credited match results after assignment.
- Starter-only and Intermediate-only check every tower the player placed during the match, including sold towers. At least one qualifying tower must be used. These restrictions apply to that player's towers. Splash-only checks every equipped tower captured at match start, including unused slots containing a tower; empty loadouts do not qualify.
- Multiplayer wins use player count at victory, so another player leaving after the result does not invalidate the quest.
- Medieval Outskirts and Outskirts are separate exact map names. Hard Difficulty Map uses the map folder's Difficulty value, independently of the selected game mode. Normal-or-harder includes Normal, Hard, Insane, Chaos and Hardcore.
- Win quests use the same eligibility as recorded wins: reward-reducing modifiers disqualify victory counters. Reduced Placement itself is not a reward-reducing modifier. Spending/damage/income can still progress on losses.
- Metrics live in server memory, then enter the loaded profile's QuestStats in the existing once-per-match payout transaction. No datastore calls per shot or cash payout, and no client-reported progress. A match credits its progress when its result is saved, matching the existing quest ledger semantics.

Test both a qualifying and mixed loadout, exact map names, single-match thresholds versus cumulative weekly thresholds, selling/upgrading towers without losing/doubling damage, and a lobby→match→lobby claim. Install both places' definitions together.
