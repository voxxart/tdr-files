# Batch 61: Noobicus animation-timed ability queue

## Studio scripts

- **Update ModuleScript:** `ServerScriptService.EnemyAttacks.Bosses.Noobicus`
- **Add ModuleScript:** `ServerScriptService.EnemyAttacks.Bosses.NoobicusSettings`
- **Update LocalScript:** `StarterPlayer.StarterPlayerScripts.NoobModeAbilitiesVFX`

Keep the existing `EnemyAttacks.Noobicus` **Script**, remotes, animations, and summoning script.

## Behavior

The server collects abilities as their cooldowns become due, including during another cast. A bounded FIFO queue retains each ability at most once. Earlier due abilities are queued first; `Order` resolves ties. Casts never overlap. Cooldowns start when the cast completes; the next queued cast waits at least two game seconds. Noobicus remains still during offensive casts and restores movement afterwards; Shield allows him to keep moving.

All timing uses the existing MatchService clock, so timescale changes affect waits and the recovery gap correctly. Ability tracks are cached once per boss, server-played at Action4 priority, and their playback speed is fitted to the configured cast duration. Late-loaded animation length is reconciled to the current point in the cast. Stomp no longer also plays a duplicate client track.

Default settings (game seconds):

| Ability | Cooldown after completion | Cast duration | Effect trigger |
|---|---:|---:|---:|
| AirStrike | 20 | 5 | damage/stun at 3 |
| Summon | 25 | 1.5 | summon/sound at 0.75 |
| Stomp | 35 | 2 | damage/stun/shockwave at 0.97 |
| Shield | 45 | 6 | shield/sound at 0.5; expires at end of cast |

These are tunable defaults, not measurements of your animation assets. Edit `Duration` and `ImpactAt` in `NoobicusSettings` to match the precise poses you want. `Recovery` defaults to 2. Initial delays are 20/25/6/45 seconds (AirStrike/Summon/Stomp/Shield). Stomp starts its first cast six game seconds after spawning; subsequent stomp cooldowns remain 35 seconds after completion.

Animations are looked up in the boss's existing `Animations` folder. `AirStrike` and `Shield` are optional dedicated **Animation** objects; both fall back to `Summon` if absent. `Stomp` and `Summon` use their existing names. No Animation Editor markers are required: the example's fixed timestamp approach is used, with animation playback fitted to the same timeline.

Existing damage amounts, targeting, stun expiry, kill handling, summon roster and low-health reward behavior are retained. Invincibility and sell-lock leases are released after cast errors and on scope cancellation. A cancelled/dead boss loses its queue and owned animation tracks. Existing independent tower stun expiry remains intact.

The client receives the configured airstrike impact timing and shield duration. Airstrike pulse and shield waits follow changes in game speed. Effects remain client-only; clients never apply tower damage or stuns.

## Studio checks

Test a long-lived Noobicus with towers: one cast at a time, due abilities retained in FIFO order, a two-second gap, and the four configured trigger poses. Change timescale during a cast; verify movement/animation recovery and subsequent queued casts. Kill Noobicus during airstrike/shield/summon and end the match mid-cast; check temporary locks, invincibility and tracks are cleaned up, no new queued casts run, and existing tower stuns still expire.
