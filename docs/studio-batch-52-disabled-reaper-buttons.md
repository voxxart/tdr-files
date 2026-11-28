# Batch 52: disabled Reaper abilities cannot receive input

Replace:

- [ ] **LocalScript** `StarterGui.GameGui.GameController`.
- [ ] **ModuleScript** `ReplicatedStorage.GameModules.UpgradeMotion`.

No new runtime objects or events. Restart the play session.

Reaper's button refresher and input handlers now share the same readiness check: owner, alive, unlock flag, stun/disable state, summoning lock and both cooldowns. Visible Disabled/Locked/Cooldown overlays also block activation. Disabled buttons lose Active, Interactable, Selectable and automatic button feedback. A delayed hold indicator revalidates before showing; a hold cancelled by disable/stun/cooldown cannot become a release summon.

Selection-specific disable listeners are disconnected when selection changes, and stale callbacks cannot overwrite the current panel's button state. Nested DISABLED markers are observed too. UpgradeMotion resets and suppresses hover/press effects for disabled buttons and watches interaction-state changes. Existing authored HoverAnims scripts remain outside this module's control; if custom scripts animate disabled buttons independently, they should likewise respect Interactable.

Server-side Reaper validation is unchanged and remains authoritative. Insufficient souls still uses existing server validation/error behavior. Test disabling before click/touch/controller input, disabling during a hold, cooldown expiry/recovery, and rapidly selecting different towers. Automated checks run the actual readiness/hold guards and motion module, including disabled-input rejection and cleanup.

## Disabled-frame follow-up

Replace only **LocalScript** `StarterGui.GameGui.GameController` if the prior batch is already installed. Reaper now uses one updater for both button properties and overlays during initial selection and periodic refresh. Disabled remains visible for DISABLED/stun/dead/casting states, Locked tracks ownership, and Cooldown tracks remaining cooldown. Restoring readiness hides the appropriate overlay and re-enables input without an old visible overlay creating a permanent lock. Other abilities retain their existing overlay logic.
