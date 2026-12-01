# Batch 65: expanded daily/weekly pools and combat tracking

Adds the user's 22 daily and 11 weekly quests with the exact requested goals/rewards (unlisted Gems are zero). Pool totals: **33 daily / 15 weekly**. The existing IntermediateHard ID and user-edited goal of **3 wins** are preserved in both places, along with the existing weekly rewards. Existing assigned quests are retained; new choices enter the next daily/weekly selection rather than resetting progress mid-period.

## BOTH places

Update these **ModuleScripts** in `ReplicatedStorage.GameModules`:

- `DailyQuests`
- `WeeklyQuests`
- `QuestTowerGroups`

No Lobby client, ShopServer, or QuestSystem.Service updates are required.

## Game place

**Update Script:**

- `ServerScriptService.Datastore`

**Update ModuleScripts:**

- `ServerScriptService.Simulation.QuestMetrics`
- `ServerScriptService.Main.TowerServer`
- `ServerScriptService.Main.Mine`
- `ServerScriptService.EnemySystem.EnemyService`
- `ServerScriptService.EnemySystem.LegacyEffects`
- `ServerScriptService.TowerSystem.DirectDamage`
- `ServerScriptService.TowerSystem.PrimaryAttack`
- `ServerScriptService.TowerSystem.SecondaryAttack`
- `ServerScriptService.TowerSystem.Phaser`
- `ServerScriptService.TowerSystem.Supports.Medic`
- `ServerScriptService.UnitSystem.Combat`
- `ServerScriptService.UnitSystem.Damage`
- `ServerScriptService.UnitSystem.Spawner`

Install these game modules together so their tracking callbacks are bound. The existing Round Begin/Finish hooks remain in use; Round is unchanged in this batch.

## Conditions and progress

- Starter/Intermediate classifications remain sourced from the user's current TowerShop snapshot.
- Eco currently means **Mob Farm**, the tower with the Farm payout behavior. Support includes TowerShop support entries plus Sergeant (a buff support). `QuestTowerGroups` is the editable classification source in both places.
- “Using Railgunner” requires placing it at least once that match. Heavy, Railgunner boss damage, Mine Layer, Flame ignition, stun, heal, unit and ability quests have ownership eligibility filters where appropriate.
- “Without eco equipped” checks both the loadout captured at match start and towers actually used. No-support restrictions likewise reject equipped or used support towers. Empty loadouts do not qualify.
- Win quests require an eligible victory, retaining the rule that reward-reducing modifiers disqualify win credit. Map difficulty is the map's Difficulty value, separate from game mode. Normal-or-harder includes Normal/Hard/Insane/Chaos/Hardcore. Map names are exact, including `Retro Path`, `Coast Line`, `Baseplate`, and `Outskirts`.
- Last Life, Death Wish and Buffed Enemies use their exact BoolValue names under Info.Modifiers. The Normal one-HP quest requires the map base's EnemyStats.Health to equal **1** and no active modifiers.
- Kill quests now use actual enemy OnDeath events. The old lifetime Kills field also counted enemies reaching the base, so it is deliberately not used for these new quests. Kill credit remains shared with the match's players, consistent with the existing shared kill model.
- Damage hooks credit post-defense, capped health/shield damage. Bosses are identified by IsBoss or IsFinalBoss. Boss burn attribution follows the owner of the selected burn damage source; repeated weaker burns do not steal it. Flame cone damage counts as Fire. Burn tick damage now also contributes to cumulative quest damage.
- Unit hits carry server-authored owner names so quest credit survives selling the spawning tower. Scrambler-created units also contribute. No duplicate credit is added to total quest damage when the owning tower already receives it.
- Stuns and ignitions count distinct enemies per player per match, not repeated refreshes of one target. Healing counts actual restored health, excluding overheal. Placement counts accepted purchases; upgrades do not count as placements. Abilities count committed server activations rather than clicks or failed requests. SRBM also rejects requests while CanBuff is not Yes.
- Defense-capped damage is used for the affected Phaser, Shotgun, splash-secondary, flame and Shocker counters instead of counting overkill in those writes.

All counters accumulate in the existing loaded profile at the once-per-match result save. There are no per-hit datastore writes or new per-enemy polling tasks. Distinct-target sets use weak keys; existing tower damage listeners disconnect on removal. UI progress still refreshes through the existing Lobby quest service.

## Validate

Check three separate Intermediate-only Hard wins before claiming. Test the new ability, placement, healing, ignition, stun, Heavy/Mine Layer/unit/Railgunner/boss/boss-fire counters, including shields, overkill, blocked hits, unit damage after tower sale, and stronger-burn ownership. Test the exact map/modifier/base-health conditions with both eligible and deliberately mixed loadouts. Install both places before testing lobby→match→lobby progression. Quest definitions are mirrored between places and should remain identical.
