# Batch 94: Reaper contract

**Lobby only. No game-place script changes.** The existing game-place saved Kills/HardWins and QuestStats.EasyDeathWish counters supply the requirements.

## Scripts to install

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.ReaperContract | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/ReaperContract.luau |
| Add | ServerScriptService.ReaperContractService | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/ReaperContractService.luau |
| Update | ServerScriptService.ShopServer | Script | Tower Defense R (Lobby)/ServerScriptService/ShopServer.server.luau |
| Update | ServerScriptService.AwardReward | Script | Tower Defense R (Lobby)/ServerScriptService/AwardReward.server.luau |
| Update | MainGUI.ShopSystem | LocalScript | Tower Defense R (Lobby)/StarterGui/ShopSystem.client.luau |

Use the existing Lobby ScreenGui name if it differs from MainGUI. Install both modules alongside the updated scripts so their requires resolve before startup.

## Contract setup

Add/name the designer-created card **Reaper** under **Shop.Contracts.GeneralArea.ScrollingFrame**, using the same layout as the other contracts. It needs three numbered quest rows (One/Two/Three or 1/2/3), the existing Completed overlay and normal purchase/claim controls:

```text
Shop.Contracts.GeneralArea.ScrollingFrame.Reaper
  Quests
    ScrollingFrame
      One
        Quest1
        Progress
          Bar, Exp, Exp1
      Two (same children)
      Three (same children)
  Completed
  Buttons
    Purchase (or Buy)
      Button
      Value (or TextLabel/Label)
      Icon
      Owned
    Claim (or Info)
      Button
      Value (or TextLabel/Label)
```

Keep the purchase Icon's authored artwork appropriate for **gems**; the script writes **6,500** to the price label. Use the normal Category StringValue if the card should participate in a particular existing category filter. All remains supported by the existing filters.

## Requirements and ownership

Unlock price: **6,500 Gems**, configured once in **ReplicatedStorage.GameModules.ReaperContract.Price**. Client and server use this same definition. Purchasing the contract unlocks its claim; it does not immediately award the tower.

| Row | Requirement | Existing saved counter |
|---|---|---|
| 1 | Kill 3,500,000 Enemies | Kills |
| 2 | Triumph Hard Mode 50 times | HardWins |
| 3 | Triumph Easy Mode with the Death Wish Modifier Enabled | QuestStats.EasyDeathWish, goal 1 |

Progress is **lifetime**, matching the existing contracts, rather than reset when the player buys the unlock. Kills/Hard wins already in saved data count. Easy + Death Wish uses the existing authoritative match metric and cannot be satisfied by ordinary Easy wins. Match-win eligibility retains the game's existing reducing-modifier rules.

The three row descriptions come from the shared Reaper definition. The client uses the exact configured statistics/goals, so copied UI wording cannot accidentally make the third objective read EasyWins instead of the modifier-specific counter.

Players who already have **Reaper in OwnedTowers** immediately see the Completed overlay, completed rows and disabled claim/purchase controls. The purchase action shows Owned. No gems are deducted and no additional unlock purchase is necessary. This ownership state is derived from the existing tower inventory; actual lifetime counters are not changed to fake completion.

## Server validation and persistence

PurchaseQuest routes the Reaper ID through ReaperContractService. The server chooses the gem currency and 6,500 price, checks existing ownership/unlock status before debiting and keeps purchase/claim work serialized per player. Client-supplied price/currency arguments cannot affect the charge. Repeat requests cannot debit again after the unlock.

AwardReward intercepts **Tower/Reaper** and checks the purchased contract plus all three server-side requirements before adding the tower. A forged direct reward event does not bypass the contract. Reaper cannot be acquired directly through the ordinary tower-shop purchase endpoint, even with a large balance; existing owners can still equip/unequip it normally.

The original **Halloween Reaper badge unlock** remains an alternate earned route. Its existing badge IDs are now verified by the server before honoring a legacy Reaper grant. Current Reaper owners need no badge lookup. Badge checks are cached and claim calls rate limited; failed badge lookups do not grant the tower. The client also avoids repeatedly requesting the old badge reward for an already owned Reaper.

Unlock/gem debits and tower grants use the existing profile saver. Successful new claims notify the player and refresh the shop. Failed saves retain the in-memory pending action; subsequent requests retry its save without charging again or inserting a second tower. Per-player locks and lookup caches are cleared on departure. Other contracts keep their existing configuration and reward handling.

## Validation

All **121 test files pass**. All five changed runtime scripts compile and whitespace checks pass. Tests execute the real shared definition/service, PurchaseQuest handler, AwardReward listener, ordinary shop endpoint and contract-card rendering. Cases include the exact gem debit and all three thresholds, ordinary Easy wins being insufficient, locked contracts with complete stats, existing-owner completion/no charge, repeated and reentrant requests, failed-save retries, direct event/shop bypass attempts, verified legacy badges, row labels/progress, the 6,500 purchase label and disabled owned controls.

Studio validation remains necessary for the authored Reaper card, gem artwork and normal live data/badge behavior.
