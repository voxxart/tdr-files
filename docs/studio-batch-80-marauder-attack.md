# Batch 80: Marauder attack cleanup

**Game place only.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.EnemyAttacks.Marauder | Script | Tower Defense R/ServerScriptService/EnemyAttacks/Marauder.server.luau |

Marauder uses the existing DirectTowerAttack behavior, with its attack settings in one definition table. An attack deals **300 flat HP damage**, including in Death Wish, instead of an automatically lethal hit. It holds movement for **4.15 game seconds** using the same shared behavior as Noob Soldier, then restores normal speed. Timescale changes and pausing follow the existing game clock.

Existing behavior remains: nearest non-flying tower within Range (default 8 studs), the Range attribute override, a 10–11 game-second attack cooldown, Attack animation and sound, and the existing cash-threshold rewards. No target means no attack or movement hold. Shared cancellation restores movement and disconnects rewards on removal, death or match end. This change adds no loops, connections or remotes, and does not require updating any shared module or Lobby script.

Validation executes the actual Marauder registration script, DirectTowerAttack, TowerDamage, nearest-tower targeting, attack scheduler and match clock against mocked Roblox boundaries. Checks cover damage in both modifier states, nearest/flying target selection, the full movement hold and recovery, pause/timescale behavior, attack overlap, Range override, duplicate tags, removal/death/match cleanup and reward attachment ownership. The existing flat-damage regression and attack-scheduler checks pass. Marauder compiles successfully and whitespace checks pass. A Studio playtest is still needed to verify the authored animation and sound assets.
