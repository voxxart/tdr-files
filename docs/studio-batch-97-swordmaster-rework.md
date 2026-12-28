# Batch 97: Swordmaster queued ability rework

**Game place only. No Lobby changes.**

Later corrections to ground targeting, sword orientation and the opening EMP are documented in [batch 98](studio-batch-98-swordmaster-targeting-and-opener.md), which supersedes those details below.

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.SwordmasterSettings | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/SwordmasterSettings.luau |
| Add | ReplicatedStorage.GameModules.SwordmasterMotion | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/SwordmasterMotion.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.Swordmaster | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Swordmaster.luau |
| Update | StarterPlayer.StarterPlayerScripts.Hardmode.Swordmaster | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Hardmode/Swordmaster.client.luau |
| Update | StarterPlayer.StarterPlayerScripts.Animations | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Animations.client.luau |
| Update | StarterPlayer.StarterPlayerScripts.EnemyRenderer | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/EnemyRenderer.client.luau |

Install both new modules together with all four updated scripts. The existing Swordmaster registration Script is unchanged. Existing dependencies include BossScope, TowerDamage, UnitAreaDamage, StunLifetime, Main.Mob and the current DoombringerMissileVisuals/DoombringerMissilePath modules. Sword Rain reuses the latter's existing DemoExplosion rendering without changing Doombringer.

## Abilities and timing

All times are **game seconds**, including cooldowns, recovery, animation fitting and effects. Each boss has one bounded queue and one active cast. Regular abilities are ordered by due time, with Settings.Order breaking ties. A cooldown starts when its cast finishes, and the default recovery between casts is four seconds. A due ability waits its turn; Shield Regen therefore has a 60-second cooldown and can be delayed by an active/queued attack.

| Ability | Default cooldown | Duration | Behavior |
|---|---:|---:|---|
| Sword Throw | 22 | 1.17 | Stops and faces a target within 200 studs. At 0.55, hides Sword and launches SwordMasterSword; a default 0.15-second flight hits for 300 damage and a five-second stun. Other towers within three ground-plane studs take 150 damage. The cosmetic sword returns and Sword becomes visible again at 0.90. |
| Sword Rain | 80 | 3 | Stops; drops five swords from 100 studs up. Launches at 0, 0.6, 1.2, 1.8 and 2.4; impacts at 0.6, 1.2, 1.8, 2.4 and 3.0. Each impact deals 600 damage and ten seconds of stun within two ground-plane studs, using DemoExplosion. Random live targets are used without repeats until the pool is exhausted. If targets die, remaining swords use the last selected location. |
| Fire Breathe | 30 | 3 | Stops and faces a tower when available. Flames and damage run from 0.3 to 2.9. All live towers take 140 DPS, totaling 364 damage for a tower present throughout the window. Ticks occur every 0.2 seconds, with the final tick clipped to the end. |
| Scream | 40 | 1.72 | Stops; impact at 0.77 deals 1,000 damage to towers within five ground-plane studs and 185 to other towers. Every live friendly unit takes 185 damage, including nearby units. |
| EMP | 35 | 1.4 | Stops; impact at 0.6 deals 200 damage and five seconds of stun to ordinary towers. A true Config.Flying or Config.Aviator BoolValue changes this to 800 damage and eight seconds of stun. EMP1/EMP2 emitters run from impact until 1.15. |
| Summon | 100 | 3.2 | Stops; starts summoning at 0.8 using the existing path-aware, cancelable Mob.Summon implementation. |
| Sword Spin | 18 | 0.85 | Stops; at 0.3 deals 250 damage and three seconds of stun to towers within five ground-plane studs. Spins clockwise during the remaining animation and returns to the original heading. |
| Shield Regen | 60 | 0.5 | Restores 5,000 shield at cast start, capped by ShieldHealth.MaxHealth when present. Emits 30 Regeneration particles. It does not stop movement; its animation is optional. |

Settings.Summons currently contains **one Endbringer, three Gliders, two Dark Knights and one Enforcer**, each with health/speed multipliers of one. Edit names, counts and multipliers there. Swordmaster's new behavior directly uses this roster; it no longer calls the legacy Swordmaster branch in Summon.server.

## Rage

Rage queues once when Health / MaxHealth reaches **25%**, then waits for the active cast and recovery to finish. It takes priority over regular queued abilities. Its animation lasts **6.5 seconds** and holds movement throughout.

- At 0.5, deals 300 damage to all towers and 600 to all friendly units. Sword is hidden and BackSword is made visible. Retains the previous rage movement increase of 1.3 times OrigSpeed after the cast.
- At 1.0, enables Weapon.Handle.Laser from Weapon.Handle.Start, deals an additional **200 damage once** to all towers and units, and stuns surviving towers for eight seconds.
- Between 1.0 and 6.0, performs six clockwise turns with smooth acceleration and deceleration. Rotation is applied inside the existing EnemyRenderer, preserving path position and ending on the original heading.
- At 6.0, disables the laser; at 6.2, restores Sword and hides BackSword. At 6.5 the cast finishes.
- **Scream, then Summon** run next, each respecting the usual four-second recovery, before the normal queue resumes. These follow-ups reset their normal cooldowns.

Other damage/stun values are the requested flat values in both normal and Death Wish play. Existing Swordmaster cash checkpoints, 40,000 pool per checkpoint, player split and Death Wish economy adjustment are preserved. The optional cash popup is now cosmetic client work; the near-defeat event-currency feedback uses the established event signature.

## Required model assets

The repository contains scripts, so confirm these assets in Studio:

- Swordmaster.Animations: **SwordThrow, SwordRain, FireBreathe, Scream, EMP, Summon, SwordSpin, Rage**. Change each Settings.Abilities entry's Animation field if the asset uses another name. ShieldRegen is optional. Tracks are server-owned Action4 tracks, fitted to the configured duration; the general animation client suppresses competing cached tracks during casts.
- Swordmaster.Sword and Swordmaster.BackSword models. Sword restores its authored transparency; BackSword finishes hidden, including interrupted rage casts.
- Swordmaster.Head.Dominus.Fire and its descendant flame emitters.
- Swordmaster.Torso.EMPATTACH.EMP1 and EMP2, with emitters initially disabled.
- Swordmaster.Torso.Regeneration ParticleEmitter, initially disabled.
- Swordmaster.Weapon.Handle.Start Attachment and Weapon.Handle.Laser Beam, initially disabled. Its original attachments and properties are restored after the cast; the distant laser endpoint is local and temporary.
- ReplicatedStorage.Particles.SwordMasterSword, a Model or BasePart. An optional **FrontOffset CFrame attribute** on the template adjusts its direction if the asset's forward axis differs. The default uses the previous sword effect's -90-degree X correction.
- ReplicatedStorage.Particles.DemoExplosion, using its existing Inner.Explosion sound and emitters. Emits 15 particles per emitter using the shared explosion renderer.
- Optional HumanoidRootPart sounds named SwordThrow, SwordSpin, Scream, EMP, Summon, Rage and Regeneration; Fire or FireBreathe is used as the client flame loop.

The server creates **ReplicatedStorage.Events.SwordMaster.Ability** if missing. No client-to-server attack request is added. Existing old SwordMaster effect remotes can remain, but the replacement client no longer subscribes to rockets, anti-air orbs or block effects.

## Validation and ownership

Damage, shield restoration, currency and summon selection run on the server. Shared tower damage handles lethal hits and death cleanup. Applied stuns expire independently of the boss. Friendly unit damage uses server health; existing UnitSystem death handling remains responsible for removal and counters.

BossScope owns casts, animation tracks, health/speed subscriptions and pending impacts. Death, removal, match replacement or canceling the boss clears its queue and restores movement. Each cast has an ID so stale cosmetic End/Impact packets do not affect a newer cast. Sword projectiles are capped at 64 client-side; shared explosion bursts are capped at 32. A single temporary effects Heartbeat disconnects when there is no work. No per-tower/per-unit render loop or new server Heartbeat is added.

**All 125 top-level test files pass**, including actual Swordmaster queue/ability execution, shared damage/stun lifetime handling, exact impact timings, five rain swords after target death, radius boundaries, 364 total fire damage, EMP bool exceptions, shield cap/cooldown, configured summons, 25% rage and follow-ups, independent bosses, source death, fatal cash checkpoints and stale matches. Client execution tests cover sword hide/recall, stable vertical flights, DemoExplosion sound/particles, fire cleanup, EMP/regen effects, weapon swapping, laser cleanup, pause/speed changes, motion easing and animation ownership. Existing renderer tests also run Swordmaster spins with the real motion module alongside the 5,000-enemy render-budget checks. All six runtime files compile and whitespace checks pass.

Live Studio testing is still required for the authored animation assets, sword orientation, particle appearance and laser direction. No Roblox playtest was available in this workspace.
