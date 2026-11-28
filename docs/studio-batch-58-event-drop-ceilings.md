# Batch 58: random event drops with a maximum

Replace these existing **ModuleScripts**:

- `ReplicatedStorage.GameModules.EventCurrencyConfig`
- `ServerScriptService.EventCurrencySystem.Quota`
- `ServerScriptService.EventCurrencySystem.Service`

`ModeQuotas` now specifies the maximum amount dropped per player in a match (Easy 145, Normal 315, Hard 650). Chance and random pile sizes remain controlled by `DropChance`, `MinAmount`, and `MaxAmount`. The final pile is trimmed to the remaining allowance. There is no guaranteed minimum and no victory top-up; the obsolete `CompleteQuotaOnVictory` setting has been removed and is ignored even if retained in Studio.

Expired/uncollected drops count toward the maximum. Failed pile creation does not. Each player's allowance is independent, survives rejoining that match, and resets for a new match. Existing pickup visuals, wallet replication, and saving are unchanged.

Test zero chance followed by victory (no payout), normal random drops, reaching the cap, and expired drops not restoring allowance.
