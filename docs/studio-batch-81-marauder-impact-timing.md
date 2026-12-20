# Batch 81: Marauder impact timing

**Game place only.** Update both scripts together:

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.EnemyAttacks.Marauder | Script | Tower Defense R/ServerScriptService/EnemyAttacks/Marauder.server.luau |
| Update | ServerScriptService.EnemyAttacks.Behaviors.DirectTowerAttack | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Behaviors/DirectTowerAttack.luau |

Marauder's attack animation and movement hold begin immediately. At **2 game seconds**, the attack deals **300 damage** and plays the existing HumanoidRootPart.Attack sound. The movement hold still ends at **4.15 game seconds total**, leaving 2.15 seconds of recovery after impact. The delay follows the same game clock as the hold, so pause and timescale changes keep the timing together.

The shared behavior supports an optional ImpactDelay; Marauder sets it to 2. Enemies without this setting retain immediate damage and their existing SoundDelay. The hold uses its original deadline so waiting for impact does not add two seconds to the movement pause or accumulate delay from a late frame. Animation/sound assets and client scripts do not change.

The original target is checked again before damage. A tower sold, removed or already dying during the windup cannot be hit. The committed swing still plays its attack sound at impact when its target has disappeared. Marauder death, tag removal and match end cancel the pending impact and sound and restore movement through the existing cleanup. Targeting, cooldowns, cash-threshold rewards and Death Wish damage remain as in batch 80.

Validation runs the actual Marauder registration, shared behavior, tower damage, target selection, scheduler and game clock against mocked Roblox boundaries. It checks no early hit/sound, damage and sound together at impact, the unchanged total hold, lethal impacts, sold targets, cancellation, death, match end, pause and speed changes. The flat-damage regression also checks that Noob Soldier and Assassin retain their original immediate damage and sound/hold timings. Both changed Luau scripts compile. A Studio playtest is still needed to verify the timing against the authored animation asset.
