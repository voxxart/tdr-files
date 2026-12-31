# Batch 117 — Fitted ice, partial thaw, slowdown hover and Swordmaster cone

Game place only. Apply after batch 116.

## Behavior

- Freeze hits now refresh a **2.5-game-second** thaw delay, both before and after full freeze.
- The first whole freeze point lost below the threshold releases full freeze immediately. Movement and ability timing resume; the remaining buildup still applies its proportional slow. At a 5,000-point threshold, 4,999 points means 99.98% slower, rather than fully frozen.
- Thaw remains 5% of the threshold per second while fully frozen and 2% while partially frozen. A shared update can cross this boundary precisely without changing the result at different frame rates. Whole-point loss still uses `math.floor` with fractional carry.
- A new hit interrupts thaw, replenishes buildup, and refreshes the delay. Filling the threshold again refreezes the enemy.
- The full-body cube is replaced with fitted ice geometry over visible body parts plus a few angular crystals. Coatings follow animated limbs through local welds. Thickness, crystal size and opacity ease down with remaining buildup after thaw releases the enemy. No separate ice/animation loop or connection is created for an enemy.
- Ice geometry excludes invisible parts and gameplay hitboxes/roots. Behavior scripts, joints, emitters, textures and decals are stripped from geometry clones. MeshPart/Part/SpecialMesh/union shapes are retained, so custom bodies keep their silhouettes.
- Ice creation is limited to two rigs per frame, 32 coated enemies, 18 source parts per enemy, 512 total ice parts, and 300 studs from the camera. Appearance updates are capped at 30 Hz; welds follow animation automatically. Distance removal, thaw, body replacement, streaming, enemy removal and renderer teardown reclaim the effects.
- `MobHoverGui.Attributes.Slowdown` (the existing mob hover UI) becomes visible for a positive slowdown, with `Input.Text` such as `-5%`, `-65%`, or `-99.98%`. It hides again when slowdown clears. Existing speed reductions and Freeze compose; temporary attack movement holds do not create a false 100% slowdown. Active stuns display 100%.
- `SlowdownPercent` and `FreezeRatio` are change-only, quantized attributes published from the existing bounded enemy sync pass. The hover display uses its existing update path, without per-mob listeners or another polling loop.
- Swordmaster Fire Breathe now uses a **55-degree total forward cone** (27.5 degrees either side). The direction is captured from the authoritative primary target at cast start, matching attack-facing presentation rather than trusting a client's model orientation. Flying/Aviator exclusions, integer damage and 0.3–2.9-second channel timing are retained. Existing reach is preserved; optional `Range` can restrict it.

## Update these seven scripts together

| Studio location | Script |
| --- | --- |
| ReplicatedStorage → GameModules | EnemyFreezeVisuals |
| ReplicatedStorage → GameModules | SwordmasterSettings |
| ServerScriptService → EnemySystem | EnemyFreeze |
| ServerScriptService → EnemySystem | EnemyService |
| ServerScriptService → EnemyAttacks → Bosses | Swordmaster |
| StarterPlayer → StarterPlayerScripts | EnemyRenderer |
| StarterGui → GameGui | GameController |

No new runtime scripts or art assets are required. Keep the existing `Attributes.Slowdown.Input` TextLabel in the mob hover panel. The optional row is safely ignored if missing.

## Tuning

- `EnemyFreeze.Settings.ThawDelay` / `FrozenHold`: both default to 2.5.
- `EnemyFreezeVisuals.Settings`: visibility/build/part limits, melt response and style update rate.
- `SwordmasterSettings.Abilities.FireBreathe.Angle`: full cone angle, default 55. Optional `Range` restricts reach; leaving it absent retains the existing reach.

## Verification

All 140 test files pass. Tests execute the actual freeze state/action clocks, renderer, fitted ice module, status publisher, hover path and Swordmaster ability handler. Cases cover threshold release/refreeze, coarse versus fine updates, pause/timescale, small enemies, composed slowdowns, stale/optional UI, mesh geometry, weld targets, smooth melting, effect cleanup and budgets, and both cone boundaries plus side/rear/air exclusions. The enemy simulation fixture includes 5,000 synthetic runtimes; it is not a live Roblox performance benchmark.

The fitted geometry and melt appearance still need a visual check with the actual enemy rigs in Roblox Studio.

This batch changes only GameController's slowdown hover helper/call. Its older unpublished loading changes remain separate and must not be included when publishing this batch.
