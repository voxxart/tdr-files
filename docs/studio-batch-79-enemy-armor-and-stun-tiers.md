# Batch 79: Enemy armor and stun resistance tiers

**Game place only.** No Lobby scripts change.

## Studio scripts

Add the shared module first, then update all of the scripts below together. Repository paths are relative to `Tower Defense R/`.

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.EnemyResistance | ModuleScript | ReplicatedStorage/GameModules/EnemyResistance.luau |
| Update | StarterGui.GameGui.GameController | LocalScript | StarterGui/GameGui/GameController.client.luau |
| Update | ServerScriptService.Main.TowerServer | ModuleScript | ServerScriptService/Main/TowerServer.luau |
| Update | ServerScriptService.Main.Mine | ModuleScript | ServerScriptService/Main/Mine.luau |
| Update | ServerScriptService.TowerSystem.DirectDamage | ModuleScript | ServerScriptService/TowerSystem/DirectDamage.luau |
| Update | ServerScriptService.TowerSystem.PrimaryAttack | ModuleScript | ServerScriptService/TowerSystem/PrimaryAttack.luau |
| Update | ServerScriptService.TowerSystem.SecondaryAttack | ModuleScript | ServerScriptService/TowerSystem/SecondaryAttack.luau |
| Update | ServerScriptService.TowerSystem.Targeting | ModuleScript | ServerScriptService/TowerSystem/Targeting.luau |
| Update | ServerScriptService.TowerSystem.Phaser | ModuleScript | ServerScriptService/TowerSystem/Phaser.luau |
| Update | ServerScriptService.UnitSystem.Targeting | ModuleScript | ServerScriptService/UnitSystem/Targeting.luau |
| Update | ServerScriptService.UnitSystem.Damage | ModuleScript | ServerScriptService/UnitSystem/Damage.luau |
| Update | ServerScriptService.UnitSystem.Combat | ModuleScript | ServerScriptService/UnitSystem/Combat.luau |
| Update | ServerScriptService.UnitSystem.Death | ModuleScript | ServerScriptService/UnitSystem/Death.luau |
| Update | ServerScriptService.EnemySystem.EnemyEffects | ModuleScript | ServerScriptService/EnemySystem/EnemyEffects.luau |
| Update | ServerScriptService.EnemySystem.EnemyService | ModuleScript | ServerScriptService/EnemySystem/EnemyService.luau |
| Update | ServerScriptService.EnemySystem.LegacyEffects | ModuleScript | ServerScriptService/EnemySystem/LegacyEffects.luau |

The updated GameController preserves the latest supplied HUD and boss-name changes. The existing Cowboy `ArcadeCoins` change remains in TowerServer.

## Enemy templates

Inside the enemy template's **EnemyStats**, keep the existing marker and add the corresponding **IntValue**:

- `Lead` with `ArmorValue` set to 1–6.
- `NoStun` with `StunValue` set to 1–6.

The values belong inside EnemyStats, alongside Health. They do not belong in a Config folder. Each resistance is independent; an enemy can have either or both.

| Value | Display | Damage reduction without LeadDetection | Stun duration reduction |
|---|---|---|---|
| 1 | I | 20% | 20% |
| 2 | II | 40% | 40% |
| 3 | III | 60% | 60% |
| 4 | IV | 80% | 80% |
| 5 | V | 99% | 99% |
| 6 | VI | 100% | 100% |

An absent marker, or a BoolValue marker set to false, disables that resistance. An existing active marker without its new IntValue retains the previous full immunity as tier VI. Out-of-range IntValue tiers clamp to 1–6. Enemy models and their authored IntValues are not automatically rewritten.

## Combat rules

LeadDetection bypasses **all** armor reductions, including VI. Primary and secondary detection stay independent: an explicit secondary value wins; an omitted secondary value inherits the main configuration. No false value is required in the main configuration.

Armor scales damage after the attack's existing applicable defense calculation. Ordinary direct attacks retain Defense; explosions retain ExplosionDefense. Attacks that previously bypassed defense retain that behavior. Damage rounds to the nearest whole number at each existing defense/armor stage: `100 / 1.5 = 67`, then armor I gives `67 * 0.8 = 54`. A 500-damage attack against tiers I–VI deals `400, 300, 200, 100, 5, 0` before health/shield caps. LeadDetection does not bypass ordinary defense.

The rules cover tower primary attacks, secondary attacks, splash, cone fire, AOE, shotgun pellets, Shocker damage, Beamer ticks, mines, Scrambler attacks, unit attacks, unit death explosions, and runtime burn/bleed ticks. Burn and bleed retain the detection setting from the source of the active strongest effect; clearing the effect clears that source setting. Legacy direct health writes are already reduced by their attack and are not reduced again by the runtime bridge. Damage counters and quest credit use the reduced, capped damage.

**Physical unit ram collisions still ignore armor and hidden detection.** Reciprocal ram health exchange retains its existing behavior.

Stun duration scales once when applied. A two-second stun lasts `1.6, 1.2, 0.8, 0.4, 0.02, 0` game seconds across tiers I–VI. LeadDetection affects armor only, not stun resistance. Shocker queues the unscaled duration for the enemy effect system, and its stun animation uses the reduced duration. StunValue replaces Shocker's previous blanket NoStun and MaxHealth-under-1500 restrictions. Already-stunned enemies retain Shocker's existing no-refresh rule. The shared effect pass mirrors IsStunned and clears it on expiry.

## UI and performance

The current hover format is preserved with Roman numerals: `HoverOverMob.Attributes.Lead.Input` displays `Armored I` through `Armored VI`; `Attributes.StunRes.Input` displays `Stun Res I` through `Stun Res VI`. The stun row checks its own marker independently of Lead. Boss attributes use the same formatter, with compatibility for an older NoStun row without an Input label.

Tier reads are constant-time child lookups against existing EnemyStats. There are no new per-enemy connections, polling loops, remotes, or per-hit tables. Existing EnemyStats cloning replicates the values. Stuns, damage-over-time effects and their mirrors continue to use the current shared simulation and game clock.

## Verification

All **110 test files** pass, including actual primary and secondary attacks, unit combat and ram, cone fire, runtime damage/effects, the legacy bridge, and the hover/boss formatter. Coverage includes all six tiers, full detection bypass, explicit secondary false overrides, defense rounding, reduced shield/overkill credit, zero-damage hits, burn/bleed source detection, no double reduction, scaled stun requests/animations, overlap, expiry and old templates. The existing 5,000-enemy integration check still passes with zero legacy effect connections. All **16 changed/new Luau scripts compile**, and whitespace checks pass.

These are deterministic Luau tests with mocked Roblox engine boundaries. A live Studio playtest remains necessary to verify authored enemy templates, particles/animations and GUI assets.
