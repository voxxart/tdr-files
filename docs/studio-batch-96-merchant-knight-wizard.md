# Batch 96: Merchant, Knight and Wizard attacks

**Game place only. No Lobby changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.EnemyAttacks.Behaviors.Merchant | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Behaviors/Merchant.luau |
| Update | ServerScriptService.EnemyAttacks.MerchantEconomy | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/MerchantEconomy.luau |
| Update | ServerScriptService.EnemyAttacks.Knight | Script | Tower Defense R/ServerScriptService/EnemyAttacks/Knight.server.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.Wizard | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Wizard.luau |

Merchant's 1,000-cash drain now clamps each player's cash to zero. Its orb can target and debuff both farms using Config.Cash and income towers using Config.CashReward, including Outlaw. The existing 50% income reduction, radius, flying exclusion, wave lifetime, overlapping-orb protection and restoration remain in place.

Knight's existing sword hit now also applies a 2.5-second stun to surviving targets. Damage, target selection, cooldown and attack timing remain unchanged.

Wizard's chain stun now deals 75 damage to each target at the existing 1.07-second impact. Its existing five-second stun uses the shared lifetime service so it expires even if Wizard dies. Shared tower damage handling clamps lethal hits and performs normal tower death cleanup. Removed chain targets cannot interrupt damage to surviving targets through a missing beam attachment. Chain size, range, cooldown and animation timing remain unchanged.

Validation: all 123 top-level test files pass. New execution tests cover low/zero cash, farm and CashReward targets, overlapping orbs, income restoration, Knight's normal/Death Wish damage and stun, Wizard's per-target damage and impact timing, lethal hits, removed chain targets, source death and match cancellation. All four changed runtime scripts compile and whitespace checks pass. Live Studio confirmation of animations and effects remains necessary.
