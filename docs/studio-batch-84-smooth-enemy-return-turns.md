# Batch 84: Smooth enemy turns after attacks

**Game place only.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | StarterPlayer.StarterPlayerScripts.EnemyRenderer | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/EnemyRenderer.client.luau |

Enemies that receive an attack-facing request now ease back toward their current path heading over **0.25 game seconds** after the existing facing hold ends. This applies to the shared enemy renderer, including Marauder and bosses using RotateMob. An explicit facing-clear request also begins this smooth return.

The transition blends orientation only. Path position and progress continue normally, and attack holds, cooldowns, damage, sounds and stuns keep their current server timing. Marauder still faces the tower for its full 4.15-second attack before the short return begins. Remembered target positions continue to cover sold/destroyed towers during the hold.

Return progress follows the renderer's existing game clock, so pausing freezes the turn and timescale changes adjust its speed. A new attack replaces an in-progress return immediately; repeated clears do not restart it. The destination is the current path heading each frame, and position is rebuilt from the current path sample to avoid drifting or slowing movement. Expiry, model removal and renderer reset release the temporary rotation. The duration is the local RETURN_TURN_DURATION constant near the top of EnemyRenderer.

This uses the existing render pass and BulkMoveTo batch. There are no new tweens, remotes, per-enemy connections or coroutines. Enemies temporarily retain the existing near rendering rate through their short return, then resume the normal distance budget.

Validation executes the actual renderer with mock Roblox boundaries. It covers full attack holds at 1x/1.5x/2x, progressive return rotation, timing at 30/60/120 render samples per second, pause/speed changes, moving/lost targets, repeated clears, a new attack interrupting recovery, unchanged path displacement/height, root removal and match reset. The existing 5,000-enemy rendering-budget check passes. EnemyRenderer compiles and whitespace checks pass. A Studio playtest is still needed to judge the visual feel with the authored enemy rigs.
