# Batch 47: confirmed Bounty placement and upgrade UI motion

Replace together:

- [ ] **ModuleScript** `ServerScriptService.Main.TowerServer`.
- [ ] **LocalScript** `StarterGui.GameGui.GameController`.

Add:

- [ ] **ModuleScript** `ReplicatedStorage.GameModules.UpgradeMotion`.

Restart the play session. **RemoteFunction** `ReplicatedStorage.Functions.PlaceBounty` is created automatically; the old OutlawBuff event remains a compatibility entry point using the same server checks. No UI assets need to be added.

## Bounty

The server now acknowledges a valid in-range enemy target before the client starts its Gunslinger/Bounty ability cooldown. Starting aim, cancelling with Q, or clicking an invalid position does not consume cooldown. Invalid targets leave aiming active for another attempt. A confirmed bounty immediately starts the buff and the full cooldown; buff/cooldown waits use game time and safely pause at zero speed. Ownership, live tower, CanBuff, target and range checks are server-side.

Entering bounty aim removes any tower preview and invalidates outstanding preview requests. Tower placement via slots, hotkeys and the final place call is blocked during bounty targeting. Q cancels aiming while not typing; clicks on UI do not place a bounty. Changing the selected tower, losing the tower, or match wrap-up clears aim. Once a placement request is submitted, its brief server-confirmation period is allowed to finish rather than pretending to cancel an already committed placement.

## Upgrade UI

UpgradeMotion replaces the old half-second panel tweens with a short smooth opening/closing transition that cancels safely when selection changes. Refreshing the same selected tower does not replay the entrance. Buttons receive subtle hover/focus and press scale feedback, and upgrading successfully pulses the Upgrade button. Buttons with their own HoverAnims keep their authored interaction animation. Existing panel layout and settings scale are preserved; per-button connections and tweens are cleaned when buttons or the controller are destroyed.

## Test

Aim for several seconds before confirming and verify cooldown stays untouched until placement. Cancel with Q, click empty space, try slots/keybinds while aiming, then place on a valid enemy. Check ownership and duplicate placement rejection, range edges, touch double-tap, pause/resume and tower removal. Verify rapid panel open/close, changing selection, upgrades via button/E and all upgrade buttons. Automated checks execute server acceptance, client aiming/Q/rejection/success flow, and motion interruption/cleanup; Studio verification is needed for visual polish and touch behavior.
