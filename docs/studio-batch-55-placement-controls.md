# Batch 55: mobile controls and desktop cursor hint

- [ ] Replace **LocalScript** `StarterGui.GameGui.GameController`.
- [ ] Add/use **Frame** `StarterGui.GameGui.PlacementControls` directly under GameGui. Customize its contents/Size in Studio; it is display-only.

Keep the existing DesktopControls frame and its cancel/rotate buttons. Restart the play session.

DesktopControls is visible only during mobile tower placement (touch enabled without a keyboard). Computers with mouse input use PlacementControls instead. Its left edge stays 6 pixels right of the cursor, with your 60-pixel downward offset, with vertical screen bounds and ScreenGui inset handling. GameController owns its Position, AnchorPoint `(0, 0.5)`, Active=false and Visible state, preserving your Size and styling. Near the right edge of the screen it remains on the right of the cursor, so it may be partly offscreen rather than flipping sides.

Both frames start hidden and disappear immediately on placement/cancellation. The existing render callback follows the cursor and updates device visibility while a preview exists; match wrap-up and bounty aiming hide the hint. No extra render connection, buttons, remotes or per-frame instance creation are added. Console-only input shows neither mouse hint nor mobile buttons.

Automated checks execute device visibility, cursor offset, inset handling, cancellation and vertical clamping. Verify styling/size and mobile controls in Studio's device emulator.

## Cursor outside the window / tiny hint fix

Replace both **LocalScript** `StarterGui.GameGui.GameController` and **ModuleScript** `ReplicatedStorage.GameModules.SettingsScale`. PlacementControls is excluded from automatic panel fitting, like existing cursor hover UI, so its authored size/UIScale is preserved near edges. The hint hides while the pointer is outside the game UI bounds and reappears at normal size when it returns. Restart the play session to clear any prior runtime fit scale. Do not opt this moving frame into SettingsScalable, which explicitly overrides transient exclusions.
