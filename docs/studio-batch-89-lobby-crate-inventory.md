# Batch 89: Lobby crate Inventory and skin reveals

The Inventory/crate feature runs in the **Lobby**. The game place also needs the two persistence updates below so its later profile saves preserve committed crate stock, skin grants and purchase receipts.

## Scripts to install

### Lobby

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.ShopServer | Script | Tower Defense R (Lobby)/ServerScriptService/ShopServer.server.luau |
| Add | ServerScriptService.CrateService | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/CrateService.luau |
| Update | MainGUI.ShopSystem | LocalScript | Tower Defense R (Lobby)/StarterGui/ShopSystem.client.luau |
| Add | MainGUI.CrateInventory | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/CrateInventory.client.luau |
| Add | ReplicatedStorage.GameModules.CrateDefinitions | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CrateDefinitions.luau |
| Add | ReplicatedStorage.GameModules.CrateProfile | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CrateProfile.luau |
| Add | ReplicatedStorage.GameModules.CratePreview | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CratePreview.luau |
| Add | ReplicatedStorage.GameModules.CrateOpening | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CrateOpening.luau |

Use the existing Lobby ScreenGui name in Studio (`MainGUI`/`Gui`); the LocalScript locates its containing ScreenGui. The ShopSystem location is its existing location, directly under that GUI.

### Game place

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.CrateProfile | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/CrateProfile.luau |
| Update | ServerScriptService.Datastore | Script | Tower Defense R/ServerScriptService/Datastore.server.luau |

Both CrateProfile copies are identical. Game-place changes only preserve the crate/purchase ledger during existing saves; they do not add an Inventory GUI or opening area to matches.

## Existing UI and assets

Replace the Currency shop page/button with `Shop.Inventory` and `Shop.Buttons.Inventory.Button`. Other shop tabs retain their existing behavior and selection gradients. Inventory uses:

```text
Shop.Inventory
  ItemArea
    ScrollingFrame
      Template (ImageButton)
        TowerName, Amount, Icon, optional UIScale
      Crates (container with its layout)
      Gadgets (left untouched)
  Template (details Frame)
    Buy
      Description
      Buttons
        Purchase
          Button, PurchaseText, OwnedText, PurchaseIcon
          RestrictedLabel, RestrictedIcon
        View
          Button, ViewText
    Viewport
      Name
        Main
      Icon
  SkinArea
    ScrollingFrame
      Template (ImageButton)
        TowerName, Chance, ViewportFrame
        optional Icon, Owned
```

The code also accepts the ZIP's `CrateArea` names in place of ItemArea/Crates, `ViewContents` in place of View, and SkinArea.Template in place of SkinArea.ScrollingFrame.Template. It always puts crate tiles in the crate container, never Gadgets. Templates remain hidden and owned clones are cleaned up. Legacy CurrencyShopProtection overlays are hidden.

The reveal uses the requested UI:

```text
GameGUI.ClaimReward
  Claim
    Button
  SkinPreview
    ViewportFrame
```

ClaimReward may instead be directly under the Lobby's main GUI. A `SkinName` text label anywhere inside ClaimReward is filled if present. Claim is only a presentation dismissal; it never grants or rerolls a reward.

Keep/copy the existing test-place assets into the Lobby:

- `ReplicatedStorage.Crates.Hallow` and `.Deluxe`, with their Intro/Open Animations, Animator and Sounds folder. Sound names match animation markers.
- `workspace.CrateOpeningArea.CratePos` and `.CameraPos`.
- `SkinSpawn` and `SkinDisplay` Attachments under the same part inside each crate model; for Hallow this is `Hallow.Crate.Mainbox.Main`.
- `ReplicatedStorage.TowerViewport.<Tower>.<Skin>` Models, with their existing `Animations.Idle` and AnimationController/Animator or Humanoid.

Remove/disable the standalone ZIP's CrateServer and CrateClient when installing this integration. ShopServer remains the only ProcessReceipt owner. The old test CrateUI and Buttons.Open/Cancel are replaced by Inventory and ClaimReward.

## Catalog and purchase behavior

CrateDefinitions uses the ZIP's Hallow and Deluxe skin pools. The Hallow developer product is **3752501192**. Deluxe's product ID remains 0, disabling paid purchases until configured; server-granted Deluxe crates work normally. Live profiles start with **zero crates**; the ZIP's two free Studio starter crates are not carried into TDR.

Fill each definition's **IconID** with the desired uploaded crate thumbnail; both icon IDs were blank in the ZIP. The same icon is used on the inventory tile and details panel. As of Batch 91, the PurchaseText label uses the current player's final developer-product price from MarketplaceService, including applicable Roblox Plus adjustments; the legacy **PriceRobux** field no longer overrides the display. The details panel uses the icon rather than generating a crate viewport.

View/Back toggles the contents list without requiring crate ownership. Each unowned skin has an equal chance; owned skins display 0%. The actual server snapshot supplies the chances; labels use four decimals and the format `16.6667% Chance` (Batch 92). Buy prompts the developer product from either the catalog or contents page, without switching pages (updated in Batch 90). A confirmed receipt adds one paid crate to inventory and does not automatically open it. Purchase prompt completion only unlocks the UI. Paid purchases/openings and new crate receipts recheck PolicyService on the server; earned crates remain usable. RestrictedLabel/RestrictedIcon replace paid purchase widgets when no eligible earned opening is available (Batch 92). View/Back remains available to inspect the contents and current odds.

Open consumes one eligible crate and adds the chosen skin to the existing **OwnedSkins** list in the same successful UpdateAsync transaction on **OfficialTDRGameData**. It does not require owning the base tower. Owned skins are excluded, including skins unlocked through other existing systems. If every skin in a pool is owned, buying/opening is disabled and stock is not consumed. The normal skin shop can equip crate rewards once its existing tower requirements are met; cached skin grids rebuild when a newly unlocked off-sale skin appears.

The animation begins only after the save succeeds. Leaving, respawning, claiming or interrupting the client reveal cannot undo the reward or grant another one. Open requests reuse an operation token if a response/save confirmation is lost, recovering the original saved reward without consuming another crate. The most recent 64 open records are retained. Developer-product receipt IDs remain recorded for durable purchase deduplication; existing currency products use the same single receipt processor and their original reward amounts.

The client retains the ZIP's camera sequence, Intro/Open animation marker sounds, reveal at **0.55 seconds** and freeze at **0.64 seconds**. The skin rises from SkinSpawn to SkinDisplay over **1.5 seconds** while retaining its original facing and remaining still after arrival; ClaimReward displays a centered **Idle** skin preview rotating at **35 degrees per second** (Batch 90). Claim restores the camera and shop. Missing/short animation assets have fallback reveal timing; missing claim UI cannot permanently trap the camera. Source assets are untouched. Clone scripts are removed and cloned parts are noncolliding, nontouching and nonqueryable.

## Server-only earned crate grant

```lua
game.ServerScriptService.ShopServer.GrantEarnedCrate:Invoke(player, "Hallow", 1)
```

This is a BindableFunction, not a RemoteFunction. It persists earned stock and updates Inventory. Amount must be an integer from 1 to 1000 and the player must have loaded data. Use this instead of directly editing a cached CrateInventory table; committed stock is the authoritative value preserved by profile saves.

## Performance and validation

Server requests are rate limited and serialized per player. Policy lookups are cached. Crate stock, reward and replay records are changed together in a retry-safe datastore callback, using one roll per request. Profile save merging preserves committed stock/skins/receipts even when an older Lobby or match profile saves later. Receipts are acknowledged only after durable success; unknown products and failed saves remain unprocessed for retry.

There is no server animation loop or persistent inventory polling loop. Skin contents previews are built only while that page is visible. An opening has one client render connection for reveal timing, rise and rotation. Tracks, model clones, preview cameras/worlds, tweens and connections are cleaned up on claim, character removal or script teardown.

**118 test files pass**, all changed runtime Luau scripts compile, and whitespace checks pass. Tests execute the real service/profile modules, receipt callback, Inventory LocalScript, opening/preview modules and shop page-selection logic. Coverage includes catalog skin compatibility, odds without crate ownership, policy restrictions, repeated receipts, lost responses, competing UpdateAsync callbacks, stale profile saves, currency products, source asset preservation, sound markers, rising reveal, rotating idle preview, camera restoration and cleanup. Existing wallet/result/quest/nametag tests also pass.

Studio/published-place playtesting is still required for the actual UI assets, crate/skin animation ownership, viewport framing and real developer-product delivery. Install the game-place persistence update along with the Lobby update, and let old live servers retire so they do not continue using the previous save code.
