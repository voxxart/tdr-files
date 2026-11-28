# Batch 56: error feedback for attempted abilities while stunned

Replace:

- [ ] **LocalScript** `StarterGui.GameGui.GameController`.
- [ ] **ModuleScript** `ServerScriptService.Main.TowerServer`.

No new runtime objects or remotes. Restart the play session.

Trying to activate an ability on a stunned tower shows the exact message `Cannot use ability while tower is stunned!` through the existing Info.Errors.Error.Message template and Sounds.Error. Client handlers reject before starting cooldown/aiming. Reaper mouse/touch/keyboard/controller activation paths have the same check; a mouse/touch UI hit check also covers disabled ability buttons that cannot emit Activated. Clicking elsewhere does not show the error. Existing rejection/overlay behavior is preserved.

The server's shared ability validator also sends the message if a stun starts between the client's check and the request. Both feedback paths have a short 0.5-second deduplication limit to avoid repeated input flooding the error area. No cooldown or ability activation is granted by showing the message.

Automated tests execute the real shared validator and pointer/client rejection helper with disabled GUI input, exact message, touch/mouse, recovery and duplicate-input cases. Verify the actual error popup and sound in Studio.
