# Batch 50: stun expiry must survive the source enemy's death

- [ ] Add **ModuleScript** `ServerScriptService.TowerSystem.StunLifetime`.
- [ ] Replace **ModuleScript** `ServerScriptService.Main.TowerServer`.
- [ ] Replace **ModuleScript** `ServerScriptService.EnemyAttacks.Bosses.Noobicus`.

Install all three together and restart the play session. No new remotes or UI assets.

StunLifetime owns a source-independent Heartbeat expiry registry. General Noobicus's stomp registers the marker before attaching it to the tower, so interruption/cancellation of the boss task cannot leave that marker without an expiry owner. It creates separate markers for overlapping applications rather than relying on setting an existing NumberValue to the same value to trigger a refresh event.

TowerServer also registers every numeric stun it observes with this manager, retaining its existing VFX, shield and overlapping-marker cleanup. Refreshes replace the independent deadline; destroyed markers/configs are released from the registry. These expiry callbacks do not use boss TaskScope, enemy health, enemy ancestry, or match-scoped delays. Existing initial-speed duration conversion is preserved.

This is additional expiry ownership for the reported source-death case. The previous tower timer was already intended to survive source death, and the exact live failure has not been reproduced in Studio here. Automated coverage executes the actual Noobicus stomp with its task interrupted and source removed before expiry, then verifies removal at the deadline, refreshed expiry and speed conversion. Test killing General Noobicus immediately after his stomp, including victory, and confirm both marker and dizzy effect disappear and abilities/attacks resume.
