# Batch 88: Stomps damage units

**Game place only. No Lobby changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ServerScriptService.EnemyAttacks.Behaviors.UnitAreaDamage | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Behaviors/UnitAreaDamage.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.Noobicus | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Noobicus.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.NoobicusSettings | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/NoobicusSettings.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.Doombringer | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Doombringer.luau |
| Update | ReplicatedStorage.GameModules.DoombringerSettings | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/DoombringerSettings.luau |
| Update | ServerScriptService.EnemyAttacks.Honorary | Script | Tower Defense R/ServerScriptService/EnemyAttacks/Honorary.server.luau |

Install the shared module and both settings updates along with the attack scripts.

All three stomp implementations in the repository now deal **100 damage to each living unit in range**. Unit damage is independent of tower damage and can be customized separately:

- Noobicus: `NoobicusSettings.Abilities.Stomp.UnitDamage`.
- Doombringer: `DoombringerSettings.Abilities.Stomp.UnitDamage`.
- Honorary: `STOMP_UNIT_DAMAGE` near the top of its script.

Each attack applies unit damage at its existing stomp impact and uses its existing 250-stud 3D radius. Noobicus and Doombringer exclude the exact outer boundary; Honorary includes it, matching their existing tower checks. Tower damage, stuns, cooldowns, animations and shockwaves are unchanged.

The shared helper scans `workspace.Units` once per impact, using each model's server `Hitbox.Position` and subtracting health from `EnemyStats.Health`. Client-positioned visible roots are never used for hit detection. Dead, zero-health and malformed models are skipped. Health is clamped to zero; the existing UnitSystem heartbeat handles death effects, removal and counters exactly once. No persistent tasks, connections, remotes or per-frame scans are added.

Validation: **116 test files pass**, all six changed Luau scripts compile and whitespace checks pass. Tests execute the shared helper and all three stomp implementations, covering pre-impact timing, custom unit damage without changing tower damage, server positions, sphere boundaries, dead/missing/invalid units, health clamping, cancellation and the existing unit death lifecycle. Roblox Studio playtesting remains necessary for live presentation.
