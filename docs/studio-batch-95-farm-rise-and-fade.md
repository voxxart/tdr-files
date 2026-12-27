# Batch 95: Farm payout popup rises and fades

**Game place only. No Lobby changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.TowerSystem.Supports.Farm | ModuleScript | Tower Defense R/ServerScriptService/TowerSystem/Supports/Farm.luau |

The farm's CashCounter keeps its authored BillboardGui.Size throughout the payout animation. The initial size reset, upward size expansion and exit size shrink are removed. Change the asset's Head.FarmAttachment.CashCounter.Size in Studio to choose its fixed display size.

It rises from StudsOffset Y=-0.2 to Y=0.301 over the existing **0.5 seconds**, using Quad Out to avoid overshooting and settling downward. The existing text/stroke fade-in remains **0.5 seconds**. After the existing **1.75-second delay**, text and outline fade out over their unchanged **0.45 seconds** while the popup stays at its raised position.

The old 0.2-second downward/size exit tween is removed. The billboard is now disabled after the existing text fade completes; canceled fades do not disable an active popup. Scope cancellation still disables the billboard. No additional loop, timer, connection source or object is added.

Payout calculations, modifier handling, QuestMetrics economy credit, cash sound, farm orbs and wave-trigger behavior are unchanged. The latest upstream timing edits are preserved, including the 0.4-second orb duration.

Validation: the module compiles, support ownership/cancellation tests pass, and a temporary execution fixture ran the actual Farm module to check fixed authored size, unchanged rise/hold/fade durations, no downward exit, completed/canceled fade behavior and unchanged cash/metrics/sound/orb effects. Whitespace checks pass. Studio visual confirmation is still needed with the farm asset.
