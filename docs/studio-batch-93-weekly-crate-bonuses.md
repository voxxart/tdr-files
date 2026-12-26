# Batch 93: Weekly bonus crates and crate sale toggles

Changes affect **both Lobby and game place**. Weekly quests can first be assigned in either place, and both profile savers must preserve the same crate reward receipts.

## Lobby scripts

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ReplicatedStorage.GameModules.CrateDefinitions | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CrateDefinitions.luau |
| Update | ReplicatedStorage.GameModules.QuestEngine | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/QuestEngine.luau |
| Update | ReplicatedStorage.GameModules.CrateProfile | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CrateProfile.luau |
| Update | ServerScriptService.CrateService | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/CrateService.luau |
| Update | ServerScriptService.QuestSystem.Service | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/QuestSystem/Service.luau |
| Update | ServerScriptService.ShopServer | Script | Tower Defense R (Lobby)/ServerScriptService/ShopServer.server.luau |
| Update | MainGUI.QuestMenu | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/QuestMenu.client.luau |

Use the Lobby's existing containing ScreenGui name if it differs from MainGUI.

## Game-place scripts

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.CrateDefinitions | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/CrateDefinitions.luau |
| Update | ReplicatedStorage.GameModules.QuestEngine | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/QuestEngine.luau |
| Update | ReplicatedStorage.GameModules.CrateProfile | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/CrateProfile.luau |
| Update | ServerScriptService.Datastore | Script | Tower Defense R/ServerScriptService/Datastore.server.luau |

Keep **CrateDefinitions, QuestEngine and CrateProfile identical in both places**. The game-place additions only support quest assignment and safe persistence; no crate opening models/UI are needed in matches. Update both places and retire old running servers together so old profile-save code does not erase the new reward receipts.

## Sale toggle

When updating an existing customized Studio catalog, preserve its product IDs, icon IDs and reward pools and add the OnSale fields. Each CrateDefinitions entry now has an explicit boolean:

```lua
OnSale = true, -- Eligible for new weekly bonuses and Robux purchase authorization.
```

`false` removes that crate from future weekly bonus selection and disables new shop purchase authorization. Existing crate tiles/contents and eligible owned-crate openings remain available. Current defaults preserve the prior availability: **Hallow=true**, **Deluxe=false**. A positive configured ProductId is also required for Robux purchases; OnSale alone does not create a developer product.

Keep crate definitions present when retiring a crate. Turn OnSale off rather than deleting definitions needed by saved inventory or already-assigned rewards. Turning a crate off sale does not revoke a promised quest reward. Existing policy checks still apply to paid actions. Valid already-charged receipts retain their existing fulfillment path even if the crate has since gone off sale.

## Assignment behavior

Only a **new Weekly assignment** whose definition does not already list `Crate` in Rewards receives the **15% bonus roll**. A success selects **one crate uniformly from the OnSale pool**. Daily quests and achievements receive no automatic roll. An empty pool means no bonus.

The result is stored on the player's weekly entry as **BonusCrateRolled** and optional **BonusCrate**. A no-bonus result is also final for that assignment. Rendering, reopening, reconnecting, progress updates and later sale changes do not reroll it. Existing active weeklies are left as they were; the feature applies when a replacement/new weekly is assigned. The normal weekly reset schedule and quest eligibility remain unchanged.

The independent draw is seeded by player/week/quest, so even an assignment reconstructed before its first profile save gives the same result with the same catalog. The player's saved entry preserves the chosen crate afterward. The shared quest definition's Rewards/RewardInputs arrays are never mutated by a personal bonus. `WEEKLY_CRATE_CHANCE=0.15` near the top of QuestEngine is the tunable chance.

An explicitly configured crate reward uses its crate ID as the input and grants one crate:

```lua
Rewards = {"Coins", "Gems", "Crate"},
RewardInputs = {1000, 150, "Hallow"},
```

Such a weekly does not also receive the random bonus. Explicit crate rewards are supported by the same validator/claim path; a crate must exist in CrateDefinitions but need not remain on sale to fulfill an existing promise.

## Claim and persistence

Claiming a completed bonus-bearing weekly grants the usual rewards plus **one earned crate**, not paid stock. This preserves eligibility for earned crate openings under paid-random-item restrictions.

The server validates the complete reward list before applying any reward. A server-owned **QuestCrateReceipts** entry identifies the quest type, period and quest ID, records the normal rewards and earned crate grant, and accompanies the claim marker. The existing profile UpdateAsync merge applies each new crate grant to the latest stored stock once and records it in the same save. It does not overwrite current stock with an older in-memory count. The receipt also preserves the accompanying normal rewards and claim marker when an older Lobby/match profile saves later.

Repeated claim requests, save callback retries and two stale sessions claiming the same weekly do not add a second bonus crate. Later stale saves cannot replenish a bonus crate that was already opened. Currency/skin/tower rewards accompanying a crate are included in the receipt synchronization. The saved assignment's bonus is preserved even if a newer local sale pool differs.

If a claim save fails, its UI remains retryable while the server retains the pending claim. Retrying saves that claim rather than granting it again. Completed presentation and Confetti follow the existing confirmed-success behavior. Inventory refreshes after the persisted grant through the existing Refresh notification; there is no additional crate grant RemoteFunction.

## Quest reward display

The optional authored widget is:

```text
QuestMenu.Quests.Daily.Quests.Template.Rewards.Crate
  Icon
  Amount
  CrateName (optional)
```

The weekly card enables this widget, fills **Amount with the crate name** (for example `Hallow`), fills optional CrateName with the same display name and uses the crate's IconID. Existing generic artwork is preserved if the definition's IconID is still blank. If this widget is absent, the quest text displays a fallback such as **+1 Hallow crate**, so the assigned reward is still visible. Normal coin/gem rewards, weekly LayoutOrder=4, claim animation, completion overlay and reset timers remain.

## Performance and validation

Assignment selection runs only when a weekly is created; no bonus polling loop or per-frame server work is added. Normal profile saves persist the assigned result. Crate receipts are processed in the existing save merge. They identify only quests carrying crate rewards, rather than adding receipts for every normal daily/achievement claim.

All **120 test files pass**, all changed runtime Luau scripts compile, and whitespace checks pass. Tests execute the actual assignment/claim engine, profile merge, live quest claim service and quest GUI. Coverage includes a 10,000-assignment distribution check, the full on-sale pool, no pool, existing crate rewards, unchanged active assignments, reconnect stability, sale changes after assignment, atomic validation, retry saves, two stale sessions, unrelated/consumed stock, game-place saves, weekly rollover, pending claim retries, widget/fallback UI, Confetti and cleanup. Crate sale authorization and earned off-sale openings are also tested.

Studio validation is still required for the authored reward widget and live cross-place datastore setup. Current active quests do not receive a retroactive bonus.
