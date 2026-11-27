# Batch 49: prevent stranded tower stun markers

- [ ] Replace **ModuleScript** `ServerScriptService.Main.TowerServer`.

Restart the play session. No new runtime scripts, events or values.

Stun expiry now uses owned server state before performing visual updates. A broken skin's dizzy effect cannot prevent expiry or leave a marker behind. Cleanup removes all numeric Stunned markers rather than only the first one and clears the compatibility StunnedUntil attribute.

Pre-existing NumberValue/IntValue markers receive refresh listeners, just like new markers. Overlapping markers keep their own deadlines; removing one no longer discards the remaining marker's expiry state. Invalid/zero durations expire safely. Marker listeners disconnect when removed, and all tower-config hooks disconnect on destruction. Tree shields defer removal of only the blocked marker so they cannot accidentally delete a newer valid stun arriving in the same dispatch period.

Existing stun duration/game-speed calculation is preserved. Test repeated boss attacks, pre-existing markers, overlapping stuns, Tree shields and towers with custom/missing dizzy effects. Confirm attacks and abilities resume after expiry. Automated tests execute the actual hooks and heartbeat with VFX failures, duplicate markers, external attribute removal, invalid values, shield races and destruction.
