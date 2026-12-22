# Batch 85: Queued Doombringer abilities

**Game place only.** Add the settings module first, then replace all four listed scripts. Update the existing Doombringer client script rather than keeping a second copy of its old gun-effect logic.

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.DoombringerSettings | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/DoombringerSettings.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.Doombringer | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Doombringer.luau |
| Update | StarterPlayer.StarterPlayerScripts.MinibossAbilities.Doombringer | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/MinibossAbilities/Doombringer.client.luau |
| Update | StarterPlayer.StarterPlayerScripts.Animations | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Animations.client.luau |
| Update | StarterPlayer.StarterPlayerScripts.Towers.Reaper | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Towers/Reaper.client.luau |

The existing **ServerScriptService.EnemyAttacks.Doombringer** registration Script, BossScope, AttackService, Summon Script, enemy models, GameController and Lobby scripts do not need updates. Doombringer creates **ReplicatedStorage.Events.DoombringerEvents.Ability** and ensures the existing **ReplicatedStorage.Events.LightningImpactFX** RemoteEvent exists. No manual remote setup is needed.

## Timing and queue

All times are game seconds. The shared settings module contains the timings, recovery, health ratios and payout pool.

| Ability | Animation asset in boss.Animations | Impact/firing window | Full duration | Movement/facing | Cooldown after completion |
|---|---|---|---|---|---|
| Railgun | RailgunShot | 1.23 | 1.35 | Stops; faces primary | 30 |
| Minigun | MinigunSpray | 0.30–3.50 | 3.82 | Stops; faces primary | 38 |
| Rage | Scream | 0.42 | 1.88 | Stops | Once at 30% HP |
| Slam | Slam | 1.19 | 1.75 | Stops; faces target tower | 15 |
| Stomp | Stomp | 0.67 | 1.21 | Stops | 32 |
| Summon | Summon | Immediate, as before | 0.75 | Keeps moving | 70 |

Regular abilities keep their previous initial cooldowns. Once ready and targetable, they enter a bounded FIFO queue, with one pending entry per ability. Entries due together use Railgun, Slam, Minigun, Stomp, Summon as the tie order. Rage enters at the front once the health ratio crosses 30%, waits for the current cast to finish, and respects the same **4-second recovery gap** as the supplied sample. A tower disappearing while an ability waits cannot block the rest of the queue. Per-ability cooldowns start after the cast completes. Abilities and their server animation tracks cannot overlap.

Server-owned Action4 animation tracks are cached and fitted to the full configured clip duration. Late-loaded lengths seek to the current cast point, and timescale/pause changes update playback through one owned speed connection. The global animation client stops cached local locomotion for stationary casts without loading a duplicate ability track. Mobile Summon retains locomotion. Walking resumes after a completed stationary cast; facing uses game-second duration and the existing smooth return renderer.

## Preserved attacks and damage

- Railgun still prioritizes flying towers by DPS × SellValue, then falls back to the nearest ground tower or a random valid tower. Its target is killed at 1.23.
- Slam still targets the nearest non-flying tower within 15 studs and kills it, now at 1.19. Its cosmetic Slam effect runs on clients.
- Minigun still selects a ground primary within 10 studs and affects the same 5-stud, 20-degree cone around that target. Its initial hit remains 2.5 HP, or 3.13 in Death Wish. The existing ten 5-HP ticks are spread across the requested firing window, preserving **52.5 / 53.13 total HP damage per selected target**. No ticks continue after 3.5 seconds. Client spin/firing sounds, muzzle effects and pause handling follow authoritative Start/Impact/ChannelEnd/End milestones.
- Stomp retains its 250-stud range, 10 damage, flying exclusion and cliff stun rules. Surviving eligible towers get a 5-second stun through the existing tower-owned StunLifetime system, so source death cannot strand the marker. Tree shields continue to handle damage-plus-stun hits through the existing hooks.
- Summon invokes the same existing SummonEnemy handler, retaining its enemy roster and multipliers.
- Rage still multiplies original movement speed by 1.3 and kills a random 25% of valid towers, or 33% in Death Wish, rounded down with the original minimum of one when targets exist. It applies its gameplay effects at the Scream impact, then restores the boosted speed after the full clip.

## Percentage-based health rewards

Health ratios use the boss's actual **EnemyStats.MaxHealth**, with spawn health as a fallback, so map/mode/player scaling does not change trigger percentages.

Cash pays once at **85%, 70%, 55%, 40%, 25%, and 10% remaining HP**: approximately every 15% lost. Each step retains the original **17,500 shared pool**, split by the existing Info.PlrValue count, and the existing Death Wish EcoDebuff/rounding formula. A large hit claims all crossed steps together; healing never resets them. The optional cash-counter animation remains, and a missing UI cannot prevent payment. The new schedule has six steps instead of the former eight flat-health thresholds.

The existing near-defeat **BPCurrency** presentation is retained at **0.5% remaining HP**, once per boss, still releasing 8 for each player through the existing event. A fatal hit also claims remaining health steps, with cancellation as a fallback if the boss disappears before another manager pass.

## Reaper lightning and cleanup

Rage sends one batch of strike positions through the existing LightningImpactFX event with a separate DoombringerStrikes action. Reaper's existing LightningStrike function renders the exact tower bolt, branches, impact and sound; it does not clone the old Lightning particle. The 0.15-second bolt build starts at 0.27 into Scream, before the 0.42 gameplay impact. The client dispatches at most four new bolts per rendered frame, and does not remove another boss's existing lightning warnings.

BossScope owns casts, cached animation tracks, temporary emitters, sounds and UI callbacks. Cancellation stops gun effects, releases movement, clears cast attributes and prevents pending hits or summons. Committed tower deaths use the existing independent teardown, and committed tower stuns retain their own expiry. Client FX remove their references and disconnect their single active heartbeat when idle, on source removal, on match end or on script destruction. No client creates gameplay stun values or applies damage.

## Verification

All **113 test files pass**. Both new integration tests execute the production boss factory, TaskScope/BossScope, game clock, native-facing boundaries, queue and damage handlers, gun/slam presentation, global animation gate and Reaper lightning dispatch against mocked Roblox engine boundaries. They cover impact times, full durations, priority/FIFO/recovery, authored cooldowns and completion-based resets, target selection, Minigun totals/cone/window, scaled health, crossed/one-shot rewards, healing, fatal drops, Death Wish rage, missing assets, sold targets, pause/speed changes, interruption and source-independent stun expiry. Existing game/lobby regression checks pass. All **5 changed/new Luau scripts compile**, and whitespace checks pass.

A live Studio test is still needed to verify the authored six animation assets, both gun muzzle hierarchies/sounds, Slam template, optional cash-counter UI and Reaper lightning module with the actual rigs. Test at 1x and accelerated speed, including killing Doombringer during each windup/channel.
