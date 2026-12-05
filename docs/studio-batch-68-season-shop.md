# Batch 68: CandyCane SeasonShop

## Lobby only

- **Add ModuleScript:** `ReplicatedStorage.GameModules.SeasonShopData`
- **Add ModuleScript:** `ServerScriptService.SeasonShopService`
- **Update Script:** `ServerScriptService.ShopServer`
- **Update ModuleScript:** `ReplicatedStorage.SkinShop`
- **Add LocalScript:** `SeasonShop` inside the normal GUI/MainGUI ScreenGui containing `SeasonShop` (repository: `StarterGui/MainGUI (THIS IS A SCREENGUI)/SeasonShop.client.luau`).

No game-place files change. Keep the user's latest ShopSystem LocalScript; it already handles opening SeasonShop and Main.Close, and those handlers were preserved.

## Prices and grants

The shop debits **playerData.CandyCanes**:

| Card name under Main.TowerArea | CandyCanes | Grant | Repeatable |
|---|---:|---|---|
| Festive Tree | 2,500 | OwnedSkins: Festive Tree | No |
| Santa Mortar | 5,275 | OwnedSkins: Santa Mortar | No |
| Festive Outlaw | 8,000 | OwnedSkins: Festive Outlaw | No |
| Coins | 2,625 | 1,000 Coins | Yes |
| Gems | 1,380 | 100 Gems | Yes |

Keep the existing event drop CurrencyKey set to CandyCanes in the game and Lobby if those drops should fund this shop. This batch does not rename or transfer existing balances between currency fields.

## UI

Each purchase uses `GUI.SeasonShop.Main.TowerArea.<CardName>.Buy.Button`. Prices are rendered into Button.GemUpgradeName. Every UIGradient named Owned/Sale within the card is switched according to server ownership. An owned skin shows Owned text, enables Owned gradients, disables Sale gradients, and disables both the purchase button and card interaction. Coin/Gem cards remain in Sale state and become usable again after each transaction finishes.

Existing viewport content, hover animation scripts, and menu open/close handlers remain in place. Optional GUI.Sounds.PurchasedSuccessful/Error sounds are used. Errors use GUI.Info.Errors.Error when available, otherwise an Output warning. The shop refreshes ownership/balance on opening and every five seconds while visible, reading loaded server data rather than the datastore.

## Ownership/equipping assets

SkinShop now registers Festive Tree under Tree, Santa Mortar under Mortar, and Festive Outlaw under Outlaw. OnSale is false in the normal shop, so seasonal skins cannot be bought there using Coins/Gems. Existing OwnedSkins/SelectedSkins formats are retained.

Supply the actual skin models in the same asset locations your existing skin selection and tower placement systems use, with these exact names. Metadata alone does not create the models or viewport assets.

## Server transactions

The server creates SeasonShopRequest (RemoteFunction) and SeasonShopState (RemoteEvent) directly in ReplicatedStorage. Clients send only the allowlisted card ID and a purchase token. Price, currency key, skin name, bundle size and ownership checks all come from the server catalog.

The balance check, debit, grant and receipt insertion occur without yielding. A per-player lock stays held through saving, so concurrent requests cannot overspend or duplicate a skin. Up to 64 recent receipts are stored in the same profile: retrying a token returns the existing result rather than charging/granting again. A token cannot be reused for a different card. New tokens permit repeat Coin/Gem purchases. Duplicate skin ownership is rejected regardless of token.

Balance, grant and receipt save together through the existing ShopServer SaveData. If saving fails, the granted purchase stays pending in the loaded profile, further purchases pause, and a shared worker retries pending saves every ten seconds. The client retains the token for uncertain requests. Normal browsing makes no datastore writes. This uses existing profile persistence and does not add a separate datastore or cross-server session-locking system.

## Validation

Tests execute exact prices/grants, one-time ownership, repeat bundles, insufficient balance, a repeated token, replay after service reload, item/token mismatch, a yielding save with a concurrent request, and a failed-save retry without duplicate grants. UI tests cover all Owned/Sale gradients, permanent skin disable, repeatable bundle state, pending/busy state and SkinShop metadata.

Studio-test existing skin ownership, all five buttons, insufficient CandyCanes, repeated Coins/Gems purchases, closing/reopening, reconnecting after purchase, and selecting/placing the purchased skins.

## Confetti and currency display follow-up

Lobby-only updates:

- **Update LocalScript:** `SeasonShop` in the normal GUI/MainGUI.
- **Update LocalScript:** `EventCurrencyBalance` in that same GUI (the repository source is named `EventCurrencyBalance.client.rbxl`, but it is plain script text).
- **Update Script:** `ServerScriptService.ShopServer`.

Confirmed purchases now play GUI.Sounds.Confetti (**Sound**) rather than PurchasedSuccessful. Duplicate receipt responses do not replay the success sound. ShopServer and the Lobby balance binding both select `SeasonShopData.CurrencyKey` (CandyCanes), so `GUI.Settings.EventCurrency.Amount` updates through the existing read-only EventCurrencyKey/EventCurrencyBalance attribute signals as soon as the server publishes the new balance. No extra polling, datastore calls or client-side currency mutation is added. Game-place drop settings and existing currency balances are not renamed or migrated.
