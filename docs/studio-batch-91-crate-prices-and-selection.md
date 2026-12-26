# Batch 91: Player-specific crate prices and existing selection effects

**Lobby only. No game-place changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | MainGUI.CrateInventory | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/CrateInventory.client.luau |

Use the existing containing Lobby ScreenGui name if it differs from MainGUI. No additional script/module, remote or GUI object is required. SkinArea's existing images and optional viewport compatibility are unchanged, following the user's correction.

## Product price

The PurchaseText label displays the current player's **PriceInRobux** returned by the client call `MarketplaceService:GetProductInfoAsync(ProductId, Enum.InfoType.Product)`. This is the final price provided by Roblox, including applicable regional pricing and Roblox Plus discounts. The code does not calculate a discount from membership or apply a second discount to Roblox's returned price. The existing Robux purchase icon accompanies the numeric label; thousands are comma-separated, for example `1,250`.

Quotes are fetched lazily for the selected purchasable crate. Successful quotes are cached for 60 seconds and refreshed on a later render after expiry; failed lookups are cached for 15 seconds to avoid repeated failed requests. There is no polling loop or per-frame price lookup. `Player.HasRobloxSubscription` changes invalidate the cache and refresh the selected quote. Responses from superseded requests are discarded, and pending requests cannot update the UI after script teardown.

While waiting, the label says `Loading price...`. If Roblox cannot return a valid price, it says `Price unavailable`; it does not show an invented or manually discounted price. Roblox's normal purchase prompt remains available and determines the actual charge. The legacy `PriceRobux` catalog field is no longer used as a display override. Open, Completed, Unavailable and Retry Opening states retain their existing behavior. Server receipt/grant logic is unchanged.

References verified against Roblox's current official documentation:

- [Roblox Plus pricing](https://create.roblox.com/docs/production/monetization/roblox-plus): use MarketplaceService to display accurate prices including Plus discounts.
- [MarketplaceService.GetProductInfoAsync](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService#GetProductInfoAsync): PriceInRobux is the actual cost; UserBasePriceInRobux and PriceDiscountDetails describe the price before discounts and applicable discounts.

## Existing crate stroke

The script no longer creates `CrateSelectionStroke`. It uses the tile's existing **UIStroke** and toggles its authored children:

```text
ItemArea.ScrollingFrame.Template
  UIStroke
    Default
    Selected
```

On the selected crate, Selected is enabled and Default is disabled. Other crates enable Default and disable Selected. `NotSelected` is supported as an alternative name for Default. These children can be UIGradients or UIStrokes, depending on the authored template. The root stroke's thickness/color and existing hover animations are preserved. Hovering, state updates and price updates retain the current selection.

Validation: all **118 test files pass**, the changed LocalScript compiles, and whitespace checks pass. The real UI test covers normal and Plus-adjusted returned prices, cache reuse/expiry, error recovery, stale in-flight responses, subscription changes, readable price formatting, teardown, one authored stroke per crate, switching Selected/Default and the existing SkinArea icons. Live Roblox pricing and authored GUI gradients still need confirmation in Studio/a published test server.
