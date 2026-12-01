# Batch 66: corrected eco/splash groups and Tree healing

## Both game and Lobby

Update **ModuleScripts** under `ReplicatedStorage.GameModules`:

- `QuestTowerGroups`: Eco includes Outlaw, Golden Outlaw, Mob Farm. Splash includes Demolitionist, Mortar, Mine Layer.
- `DailyQuests`: the healing quest requires ownership of either Medic or Tree.

These groups apply to eligibility and both equipped/used tower restrictions through the existing QuestMetrics logic. No reroll/reset is forced; existing quest progress and claims remain intact.

## Game only

Update **ModuleScripts**:

- `ServerScriptService.Main.TowerServer`: Outlaw/Golden Outlaw kill-threshold cash rewards and successful bounty payouts now feed the same economy counter as farm income. Counting occurs alongside the actual cash credit, preserving the existing once-only bounty guard.
- `ServerScriptService.TowerSystem.Supports.Tree`: actual restored HP from Tree's AOE healing contributes to the owner's Healing counter. Capped overheal, full-health targets, and shield damage restoration are not added as new healing.

Tree's source Config supplies ownership, so Tree healing is credited even where the support starts without an explicit Player argument. Existing Medic tracking and Mob Farm payouts are unchanged. No extra workers or datastore requests are added.

Tests execute the actual Outlaw payout and Tree healing snippets, verify the groups/eligibility, and rerun Bounty validation. Studio-test a mix of Outlaw and Golden Outlaw bounty/passive income, a Mine Layer-only Splash loadout, and a Tree/Medic healing quest through a match result save.
