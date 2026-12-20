# Batch 82: Marauder impact stun

**Game place only.** Update both scripts together:

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.EnemyAttacks.Marauder | Script | Tower Defense R/ServerScriptService/EnemyAttacks/Marauder.server.luau |
| Update | ServerScriptService.EnemyAttacks.Behaviors.DirectTowerAttack | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Behaviors/DirectTowerAttack.luau |

Marauder applies a **5-second stun** to the surviving tower it shoots. The stun is committed with the **300 damage** at the **2-second impact point**, followed by the attack sound. The full movement hold remains **4.15 game seconds**. Only the shot target is stunned; there is no splash stun.

The shared direct-attack behavior now accepts an optional StunDuration. Marauder sets it to 5; the other direct attackers keep their existing behavior. It uses the existing **ServerScriptService.TowerSystem.StunLifetime** module and the current TowerServer stun hooks. These dependencies are already installed; this batch does not change them or add a new module.

The tower must still be valid and alive after the damage. A tower removed or sold during windup, a lethal hit, or an attack cancelled before impact cannot create a stun. Tree's existing shield protection blocks the damage and follow-up stun and cleanses earlier stuns when the shield breaks. Once applied, the stun is owned by the tower's existing expiry system, so Marauder's death or attack cancellation cannot strand it. Overlapping markers retain their proper deadlines and the ability-blocking attribute clears after the final stun expires. Stun duration uses the existing tower-stun timescale rules.

Validation executes the actual Marauder script, DirectTowerAttack, TowerDamage, nearest-tower targeting, shared attack scheduler, MatchClock, StunLifetime, TowerServer stun/shield hooks and Tree HP protection against mocked Roblox boundaries. Checks cover a five-second stun only on the shot target at impact; no early, lethal or cancelled stun; Tree shield blocking/cleansing; source death after impact; duplicate stuns and independent expiry; ability deadline cleanup; and the existing hit, sound and movement timings. Both changed Luau scripts compile, and whitespace checks pass. A Studio playtest is still needed for authored assets and engine integration.
