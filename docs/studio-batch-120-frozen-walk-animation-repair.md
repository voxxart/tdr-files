# Batch 120 — Frozen walk animation repair

Game place only. Update both scripts together:

| Studio location | Script |
| --- | --- |
| ReplicatedStorage → GameModules | EnemyAnimationBudget |
| StarterPlayer → StarterPlayerScripts | Animations |

## Fix

The animation budget previously corrected a track when the Frozen state or frost ratio changed. A delayed Play/speed update after that transition could leave a walk running at full speed until another state change, such as a timescale toggle, reapplied its speed.

The existing shared update now reconciles playing cached tracks while frozen/paused and Walk/Walk2 tracks while partially frost-slowed. This also catches a cached track that starts playing after the freeze transition. It adjusts speed without restarting the animation or moving its TimePosition.

Speed writes are skipped when the track already has the correct rate. Float32 rounding is tolerated to avoid repeated writes; full pause enforces an exact zero and tiny partial-frost speeds remain supported. The bounded update count and existing animation scheduler are reused, with no new per-enemy event connections, timers, remotes, or background loops.

The existing thaw cycle, frost-scaled walking, timescale behavior, attack timing, and offscreen phase handling remain in effect.

## Verification

The regression test reproduced the late speed overwrite against the previous code and passes with the fix. It exercises 1×, 1.5× and 2× timescale, tracks starting after freeze, preserved walk pose, partial-frost speed recovery, unchanged partial-frost attack rates, and no redundant writes for a valid engine float speed. The 140-file test suite passes; both runtime scripts compile and whitespace checks pass.

The regression uses mocked engine boundaries; confirm the reported intermittent case with the actual enemy rigs in Roblox Studio.

Older unpublished loading/admission changes are excluded from this batch.
