# Batch 116 — Freeze tower archetype (Game place only)

## Tower setup

Add this to each tower model’s existing `Config` (including its upgrade templates when applicable):

```text
Config
└─ FreezeStats (Folder)
   └─ FreezeAmount (IntValue or NumberValue, e.g. 10)
```

The folder enables Freeze on ordinary primary shots, including burst shots. Keep the tower’s normal Range, Cooldown, targeting, animations and other required configuration. Damage can be 0 for a freeze-only tower, or a positive number for damage plus freeze. No additional Freeze BoolValue or remote is needed. If using TowerData upgrade overrides, author `["FreezeStats.FreezeAmount"] = amount` inside the upgrade’s `Config` table and keep the folder on the base template.

## Behavior

- Full freeze requires 50% of the enemy’s actual, scaled maximum HP. At 10,000 max HP, the threshold is 5,000; 500 uninterrupted shots of 10 Freeze fill it. Multiple towers share the same enemy buildup.
- Before full freeze, the movement slow equals buildup divided by the threshold. 250 / 5,000 = 5% slower. It reverses as buildup thaws and composes with existing speed changes and ordinary stuns without overwriting Speed/OrigSpeed.
- A positive, nonimmune freeze hit refreshes the thaw delay. After **5 game seconds without another hit**, normal buildup loses **2% of the threshold per second**. Fully frozen enemies lose **5% per second** after the same idle delay, following the clarified request.
- Thaw removes `math.floor` whole freeze points, carrying fractional loss between updates so frame rate cannot change the thaw rate and small enemies can still thaw. Freeze inflicted per hit may be fractional after resistance.
- Once fully frozen, the enemy stays immobilized until all buildup thaws to zero. Further hits replenish buildup, capped at the threshold, and refresh the thaw delay.
- Full freeze holds the current Walk/ability animation pose. The frozen enemy cannot move, turn, start another attack, finish an attack windup, summon, or apply its passive aura. Existing attack timing resumes after thaw.
- Frozen enemies get a translucent light-blue ice shell, rendered locally. Active shells are capped at 64 within 300 studs; gameplay freeze remains authoritative for every enemy.
- No buildup/thaw loop, event connection or remote is created per enemy. Freeze uses the existing server simulation, bounded speed-sync packets, one state-transition attribute, existing client render/animation loops, and shared game-time timer scheduling. Paused delayed boss callbacks park until thaw rather than polling.

## Enemy resistance

Optional `EnemyStats.NoFreeze` BoolValue (`true`) plus `EnemyStats.FreezeValue` IntValue selects the resistance tier. It reduces **freeze added per hit**, independently of armor and stun resistance.

| FreezeValue | Reduction | Freeze retained per hit |
| --- | --- | --- |
| 1 / I | 20% | 80% |
| 2 / II | 40% | 60% |
| 3 / III | 60% | 40% |
| 4 / IV | 80% | 20% |
| 5 / V | 99% | 1% |
| 6 / VI | 100% | 0% |

Missing/false NoFreeze means no freeze resistance. NoFreeze true without a valid IntValue retains full immunity. Invincible enemies reject freeze. FreezeValue here is the **resistance tier**, not the accumulated buildup; buildup is stored server-side on the enemy runtime.

## Tuning

- `EnemySystem.EnemyFreeze.Settings`: threshold ratio, idle delay, frozen idle delay, normal thaw fraction, frozen thaw multiplier.
- `ReplicatedStorage.GameModules.EnemyFreezeVisuals.Settings`: visible ice-shell cap and distance.

## Studio script list

Install these together in the **Game place**. New `.luau` modules are ModuleScripts; `.client.luau` files are LocalScripts and `.server.luau` files are Scripts. Existing names/locations stay the same.

| Action | Studio path |
| --- | --- |
| Update | `ReplicatedStorage → GameModules → DoombringerMissileVisuals` |
| Update | `ReplicatedStorage → GameModules → EnemyAnimationBudget` |
| Add ModuleScript | `ReplicatedStorage → GameModules → EnemyFreezeVisuals` |
| Update | `ReplicatedStorage → GameModules → EnemyResistance` |
| Update | `ServerScriptService → EnemyAttacks → AttackService` |
| Update | `ServerScriptService → EnemyAttacks → AuraService` |
| Update | `ServerScriptService → EnemyAttacks → Behaviors → DirectTowerAttack` |
| Update | `ServerScriptService → EnemyAttacks → Behaviors → Enforcer` |
| Update | `ServerScriptService → EnemyAttacks → Behaviors → Marksman` |
| Update | `ServerScriptService → EnemyAttacks → Behaviors → Merchant` |
| Update | `ServerScriptService → EnemyAttacks → Behaviors → Summon` |
| Update | `ServerScriptService → EnemyAttacks → BossScope` |
| Update | `ServerScriptService → EnemyAttacks → Bosses → Doombringer` |
| Update | `ServerScriptService → EnemyAttacks → Bosses → NoobJuggernaut` |
| Update | `ServerScriptService → EnemyAttacks → Bosses → Noobicus` |
| Update | `ServerScriptService → EnemyAttacks → Bosses → PlagueDoctor` |
| Update | `ServerScriptService → EnemyAttacks → Bosses → Swordmaster` |
| Update | `ServerScriptService → EnemyAttacks → Bosses → Wizard` |
| Update | `ServerScriptService → EnemyAttacks → Honorary` |
| Update | `ServerScriptService → EnemyAttacks → MerchantEconomy` |
| Update | `ServerScriptService → EnemySystem → EnemyEffects` |
| Add ModuleScript | `ServerScriptService → EnemySystem → EnemyFreeze` |
| Update | `ServerScriptService → EnemySystem → EnemyRuntime` |
| Update | `ServerScriptService → EnemySystem → EnemyService` |
| Update | `ServerScriptService → Simulation → AttackScheduler` |
| Add ModuleScript | `ServerScriptService → Simulation → EnemyActionClock` |
| Update | `ServerScriptService → Simulation → MatchService` |
| Update | `ServerScriptService → Summon` |
| Update | `ServerScriptService → TowerSystem → PrimaryAttack` |
| Update | `ServerScriptService → TowerSystem → ProjectilePrediction` |
| Update | `StarterPlayer → StarterPlayerScripts → Animations` |
| Update | `StarterPlayer → StarterPlayerScripts → EnemyRenderer` |
| Update | `StarterPlayer → StarterPlayerScripts → Hardmode → Swordmaster` |
| Update | `StarterPlayer → StarterPlayerScripts → MinibossAbilities → Doombringer` |


## Verification

- All 139 repository test files passed, including actual Freeze/primary-shot/resistance/match-clock/attack-scheduler/BossScope execution, 500-shot threshold, 2%/5% floor thaw, timescale/pause, frozen windup impact suppression, animation pose preservation, offscreen virtualization and ice-shell cleanup/caps.
- Existing enemy-service tests run with 5,000 synthetic live runtimes and confirm freeze adds no per-enemy update connections. This is a mocked-engine regression test, not a Roblox performance benchmark.
- Changed/new runtime scripts compile with Luau; whitespace checks pass.
- Check the final ice-shell appearance and actual animations in Roblox Studio with your tower/enemy assets.

This batch excludes the older, unpublished matchmaking/loading edits.
