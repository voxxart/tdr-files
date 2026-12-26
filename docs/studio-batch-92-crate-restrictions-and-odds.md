# Batch 92: Restricted paid crates and four-decimal odds

**Lobby only. No game-place changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.CrateService | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/CrateService.luau |
| Update | MainGUI.CrateInventory | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/CrateInventory.client.luau |

Use the existing Lobby ScreenGui name if it differs from MainGUI. Keep the existing ShopServer receipt handler installed; it delegates to CrateService and does not change in this batch.

## Restricted purchase UI

Add the authored restriction widgets beside the existing purchase widgets in the Inventory details template:

```text
Shop.Inventory.Template.Buy.Buttons.Purchase
  Button
  PurchaseText
  PurchaseIcon
  OwnedText
  RestrictedLabel
  RestrictedIcon
```

When the server reports paid-random-item restrictions and there is no eligible earned crate to open, RestrictedLabel and RestrictedIcon become visible. PurchaseText, PurchaseIcon and OwnedText are hidden and the action button is noninteractive. RestrictedLabel retains its authored text/style. The View/Back button and contents list remain usable.

With an earned crate available, the action instead displays Open and remains enabled; both restriction widgets and Robux purchase widgets are hidden. Once eligible earned stock runs out, the restricted presentation returns. Paid stock is preserved in the saved inventory and is not consumed while restricted. Recovering a previously committed opening through its retry token remains possible and cannot consume stock or grant a second reward.

## Server enforcement and Roblox policy

Eligibility comes from the server's **PolicyService.GetPolicyInfoForPlayerAsync** result, specifically **ArePaidRandomItemsRestricted**. It is not inferred from a country list, a UI flag, a client argument or a client subscription property. Only an explicit boolean false permits paid-random-item actions; failed/malformed policy responses deny them.

Read-only snapshots retain the existing policy cache. Every Purchase/Open request and every crate receipt refreshes the policy check on the server, so a cached earlier allowance cannot authorize a restricted action. The Purchase endpoint returns no product ID when restricted, and the client also checks the authoritative PaidAllowed field before prompting. Free earned stock remains usable even when the policy service is unavailable. Non-random currency products retain their existing receipt handling.

New crate receipts are checked again before a paid crate grant is committed, covering a modified client that directly invokes Roblox's product prompt. A rejected/failed-policy receipt remains **NotProcessedYet** without a new grant or receipt acknowledgment, allowing later processing rather than dropping it. Already fulfilled receipt IDs are safely acknowledged without another grant, including when the player has since become restricted.

**Roblox also restricts interaction with paid random item generators, not only the initial Robux purchase.** Restricted players therefore retain access to **earned/free crate openings**, while Robux-funded openings remain blocked. Existing earned/paid stock tracking is preserved for this distinction. See [PolicyService.GetPolicyInfoForPlayerAsync](https://create.roblox.com/docs/reference/engine/classes/PolicyService#GetPolicyInfoForPlayerAsync).

ProcessReceipt handles fulfillment after Roblox processes a transaction; it cannot cancel or refund a Roblox charge or prevent a modified client from attempting Roblox's own prompt. The server denies authorization/new paid-crate fulfillment under restriction and keeps rejected receipts pending. Configure/test the product and Roblox purchase flow accordingly; do not treat a denied receipt as a canceled charge.

## Chance labels

Each displayed percentage uses **four decimal places** plus `% Chance`, for example `16.6667% Chance`, `20.0000% Chance` and `0.0000% Chance`. The exact unrounded server probability remains unchanged, and owned skins still have no chance of dropping. The contents description reflects the new display precision. This formatting change alone is not a guarantee of platform-policy compliance.

## Validation

All **118 test files pass**; both runtime scripts compile and whitespace checks pass. Actual service and UI tests cover server policy refresh despite cached allowance, client-flag bypass attempts, direct-prompt receipts, missing/failed policy data, duplicate receipt acknowledgment, paid-stock preservation, eligible earned openings, restriction label/icon visibility and disabled interaction, restored eligible pricing, four-decimal chance strings, and the existing saved reward/retry/claim behavior.

Studio/published-server checks are still needed for the authored widgets and Roblox's live policy/product responses.
