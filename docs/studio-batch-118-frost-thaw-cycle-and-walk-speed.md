# Batch 118 — Frost thaw cycle and walk speed

Game place only. Apply after batch 117.

## Behavior

- Thawing uses game time and respects timescale. Pausing the match pauses thaw; 2× timescale thaws twice as fast in real time.
- Buildup that has never reached full freeze thaws at **2% of the freeze threshold per game second**.
- Reaching full freeze latches **5% per game second** for the rest of that buildup cycle. Losing full freeze, receiving more frost, or refreezing does not reset the rate. Once buildup reaches zero, the next cycle starts at 2% again.
- The existing 2.5-game-second idle delay, whole-point thaw loss, threshold release, ice melting, and freeze resistance remain in effect.
- Enemy Walk and Walk2 animations multiply their authored speed by `timescale × (1 − frost fraction)`. A 90% frost slowdown plays Walk at 0.1× at normal timescale or 0.2× at 2× timescale. Full freeze still holds the current pose. Ordinary attacks keep their normal timing while partially slowed.
- The existing shared animation budget updates only the relevant playing walk tracks when frost changes. Offscreen and delayed-loaded walk tracks integrate changing frost speed, so returning on screen preserves the correct phase without restarting the walk.
- FreezeRatio keeps its full precision within the existing bounded sync pass. High-health bosses can lose full freeze without their partially slowed walk being rounded back to zero speed. No new remote, timer loop, or per-enemy event connection is added.

## Update these four scripts

| Studio location | Script |
| --- | --- |
| ReplicatedStorage → GameModules | EnemyAnimationBudget |
| ServerScriptService → EnemySystem | EnemyFreeze |
| ServerScriptService → EnemySystem | EnemyService |
| StarterPlayer → StarterPlayerScripts | Animations |

No new scripts, UI, configuration values or assets are required.

## Verification

The 140-file test suite passes. Regression tests cover the 2% → 5% → zero → 2% cycle, partial replenishment/refreezing, game pause and timescale, small-enemy/fractional thaw, visible Walk/Walk2 rates, unchanged attack rates, authored animation speed overrides, high-health bosses, offscreen phase preservation with changing frost, delayed loading and full-freeze/manual animation pauses.

Actual animation appearance should still be checked with the game's rigs in Roblox Studio. Older unpublished loading/admission edits are excluded from this batch.
