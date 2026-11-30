# Batch 64: event currency in the Lobby

## Lobby changes

- **Update Script:** `ServerScriptService.ShopServer`
- **Add ModuleScript:** `ReplicatedStorage.GameModules.EventCurrencyConfig` (copy the same configuration used by the game place).

The existing Lobby EventCurrencyBalance LocalScript already reads `EventCurrencyKey` and `EventCurrencyBalance`. ShopServer now publishes both from the loaded profile after loading/BP conversion, when GetData is read, and after successful saves. The Lobby must use the same CurrencyKey as the game (default `EventCurrency`; a configured event key such as CandyCanes is also supported). This is a numeric saved field, not a client-owned balance.

The Lobby BP conversion previously checked Pumpkins against RequiredPumpkins but deducted EventCurrency. It now deducts Pumpkins, protecting the unrelated event-currency bank. This prevents further incorrect deductions; it does not reconstruct historical losses from earlier saves.

## Game place

No game-place files changed. The existing Wallet already credits playerData[CurrencyKey] directly, publishes a read-only attribute mirror, marks the profile dirty, and the existing Datastore saves dirty currency on disconnect/shutdown. No per-pickup datastore requests or balance replication loops were added.

## Validation

`tests/lobby-event-currency.py` executes the actual wallet, Lobby BP conversion, balance publisher and SaveData code. It covers crediting profile data, save/reload into the Lobby, correct BP deductions, configured key changes and saving the balance again. The existing event-currency server test covers actual game datastore load/disconnect persistence.

After installing, collect a small amount in a match and return to the Lobby, then reconnect. Check GetData's configured field and the HUD, including a profile with enough Pumpkins for BP progression. Use the same published datastore/environment when comparing Studio and live sessions.
