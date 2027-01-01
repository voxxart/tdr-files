# Batch 121 — Retain enemy animation registration during cache rebuilds

Game place only. Update both scripts together:

| Studio location | Script |
| --- | --- |
| ReplicatedStorage → GameModules | EnemyAnimationBudget |
| StarterPlayer → StarterPlayerScripts | Animations |

## Reproduced bug

`playAnimation` first registers an enemy through the animation budget's `Request`, then loads its animation. If its AnimationController, Animator or Animations folder has been replaced, `getAnimationState` cleans up the old animation cache. That cleanup also removed the enemy from the budget. Its replacement walk could play outside subsequent freeze updates, while the separate global timescale callback could still find the new cached track and correct its speed.

The new lifecycle regression executes that actual request → cache rebuild → playback path and fails against the previous implementation because controller replacement loses the registration. This is distinct from the late speed-write case covered by batch 120.

## Fix

- Cache/controller replacement preserves the live enemy's budget record, freeze/manual pause state and clocks.
- Old cached and virtual track handles are invalidated, while pending animation requests retain their timestamps. Old animation state connections and tracks still receive normal cleanup.
- Playback completion restores registration if an enemy reaches it without a budget record, covering retry/direct playback paths that do not make a fresh Request.
- Permanent enemy removal and script cleanup still remove registration. Towers and units are not registered as enemies by this recovery path.
- No new remote, per-enemy polling loop, timer or event connection is added.

## Verification

All 141 test files pass, including actual controller/folder replacement, repeated rebuilds without duplicate budget entries, full/partial frost at 1×/1.5×/2×, replacement during freeze, offscreen replacement/pending playback, retry recovery, old-state cleanup, permanent removal and tower exclusion. Both runtime scripts compile and whitespace checks pass.

This reproduces a concrete registration bug through mocked engine boundaries; confirm the reported intermittent case with the actual rigs in Roblox Studio. Older unpublished loading/admission changes remain excluded.
