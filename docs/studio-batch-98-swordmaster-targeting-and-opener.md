# Batch 98: Swordmaster ground targeting, sword direction and opening EMP

**Game place only. No Lobby changes.** Requires the Swordmaster rework from batch 97.

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ReplicatedStorage.GameModules.SwordmasterSettings | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/SwordmasterSettings.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.Swordmaster | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Swordmaster.luau |
| Update | StarterPlayer.StarterPlayerScripts.Hardmode.Swordmaster | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Hardmode/Swordmaster.client.luau |

## Fire Breathe and Sword Spin

Fire Breathe deals integer damage using math.floor on its accumulated damage budget. Each hit subtracts the previously applied integer budget from the latest floored total, carrying fractional damage forward between ticks instead of losing it on every tick. At the default 140 DPS over 0.3--2.9 game seconds, a tower present throughout still takes 364 total damage. A fractional configured DPS also produces integer hits and a floored total.

Both Fire Breathe and Sword Spin skip towers with a true Config.Flying or Config.Aviator BoolValue. Neither attack starts when only airborne targets are eligible. Fire Breathe also chooses a grounded tower for facing. False BoolValues do not make a tower airborne. Sword Spin applies neither damage nor stun to airborne towers.

## Sword model direction

SwordMasterSword now travels tip-first, using the downward local axis of its PrimaryPart (-UpVector), matching the supplied sword image. The client compensates for the model pivot relative to that part, so a rotated or offset pivot cannot reverse the blade or pull it away from the path. The same rule applies to outgoing throws, vertical rain and returning swords. Facing uses the current path segment, including a frame that crosses the turnaround point.

The former FrontOffset attribute is no longer read for this sword. No attribute or model edit is needed. Models without a PrimaryPart fall back to their first BasePart; standalone BasePart templates are supported too. The template remains ReplicatedStorage.Particles.SwordMasterSword.

## Opening EMP

SwordmasterSettings.SpawnEMPDelay is **8 game seconds**. Swordmaster walks until the delay elapses, then starts EMP as its first ability. Its existing 0.6-second impact offset means damage/particles occur about 8.6 game seconds after spawn. The existing 1.4-second EMP animation and four-second recovery remain in place.

Regular ability cooldowns retain their spawn-based initial deadlines and join the existing queue after the opener. EMP's normal cooldown restarts when the opening cast ends, preventing an overdue duplicate EMP. Low-health rage waits for the opening EMP and recovery, then takes its normal priority. The delay pauses and scales with the match clock; death, removal or changing matches prevents an unstarted opener from firing. No extra timer thread or Heartbeat is created.

Validation: all 125 top-level test files pass. Extended execution tests cover integer default/fractional fire damage, Flying/Aviator exclusions, false flags, grounded facing, air-only pools, opening EMP timing/cooldown/queue order, pause and speed changes, low-health rage, death and match cancellation. Client tests check actual tip direction for horizontal, diagonal, vertical and returning flight, model pivot compensation, BasePart templates and legacy FrontOffset attributes. All three changed runtime files compile; whitespace checks pass. Confirm the sword appearance and orientation with the authored asset in Studio.
