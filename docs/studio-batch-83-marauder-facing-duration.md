# Batch 83: Marauder facing recovery

**Game place only.** Update both scripts together:

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.EnemyAttacks.Behaviors.DirectTowerAttack | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Behaviors/DirectTowerAttack.luau |
| Update | StarterPlayer.StarterPlayerScripts.EnemyRenderer | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/EnemyRenderer.client.luau |

Marauder keeps facing its target for the full **4.15 game-second attack**, including the recovery after its shot at 2 seconds. It then returns to its path facing. Damage remains 300, the impact sound still plays at 2 seconds, and the shot target's stun remains 5 seconds. Marauder's Script does not change in this batch.

The shared direct-attack behavior had divided its facing duration by GameSpeed, while EnemyRenderer already counted facing duration using a game clock. At 2x speed, a 4.15-second hold became only 2.075 game seconds of facing, ending just after the impact. DirectTowerAttack now sends the unscaled game-second hold, matching the server movement pause and the renderer's existing clock. This also corrects facing duration for other direct attackers using that shared behavior, without changing their attack settings.

The renderer now remembers the most recent target position for the current facing request. A tower sold or destroyed during recovery cannot end that request early. While the target remains present it continues to follow the target's position. Expiry or an explicit clear removes both the target reference and saved position, and model removal also releases them. New rotation requests replace the previous one. There are no extra loops, connections, remote messages or per-frame tables. Saved facing uses the existing rendering budget.

Validation executes the actual Marauder attack and asserts that facing is sent as 4.15 game seconds at normal and accelerated speeds. The actual renderer is tested at 1x, 1.5x and 2x before/after impact and near the recovery deadline, including target loss, moving targets, pause, speed changes, replacement/clear requests, expiry, root removal and match cleanup. Its existing 5,000-enemy rendering-budget check still passes. Both changed Luau scripts compile and whitespace checks pass. A Studio playtest is still needed to confirm authored animation assets visually.
