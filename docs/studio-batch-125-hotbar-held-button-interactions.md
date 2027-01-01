# Batch 125 — Match hotbar key holds to authored mouse hover

Game place only. Update the module and replace the source of the existing InteractionsScript in each of the six hotbar buttons. Keep each script's HoverSize and TweenTime values. Use one interaction script per button.

| Action | Studio location | Type |
| --- | --- | --- |
| Update | ReplicatedStorage → GameModules → AbilityHotbar | ModuleScript |
| Replace source | StarterGui → GameGui → AbilityHotbar → CTA → InteractionsScript | LocalScript |
| Replace source | StarterGui → GameGui → AbilityHotbar → Cavalry → InteractionsScript | LocalScript |
| Replace source | StarterGui → GameGui → AbilityHotbar → Gunslinger → InteractionsScript | LocalScript |
| Replace source | StarterGui → GameGui → AbilityHotbar → SergeantRage → InteractionsScript | LocalScript |
| Replace source | StarterGui → GameGui → AbilityHotbar → HelicopterAbilities → Follow → InteractionsScript | LocalScript |
| Replace source | StarterGui → GameGui → AbilityHotbar → HelicopterAbilities → Pursuit → InteractionsScript | LocalScript |

The repository contains a matching InteractionsScript.client.luau at each button's path. All six copies use identical source. Replace the existing source instead of leaving a second hover script running on the same button.

## Behavior

The hotbar publishes the local Boolean attribute AbilityHotbarHeld while the corresponding key is held. Upgrade-panel key presses do not set it on the hotbar. Key release, focus loss, text input focus, opening the upgrade panel, blocked hotbar input, removing the last tower of a type and script teardown clear held state.

Each button's supplied hover script now combines mouse-over and keyboard-held state. Either source produces the same effect:

- HoverSize scaling, capped between 1 and 1.05, preserving both UDim scale and offset components.
- TweenTime with Quint/Out easing.
- The supplied sound rbxassetid://6324790483, played once when entering the effective hover state.
- The existing UIStroke.Default disabled and UIStroke.Afford enabled.

Leaving the button with the mouse while the key remains held keeps the appearance. Releasing the key while the mouse is still over the button also keeps it. The button returns to its base size/default stroke only after both sources are released. Its existing leave animation is called once on that transition. UIInteractionsPluginModule is supported as supplied, with UIInteractionsModule as a fallback for the repository's Game layout.

Switching between mouse and keyboard does not recapture an enlarged size, restart the tween or replay the sound. Interrupted enter/exit tweens are cancelled; repeated hover cycles do not cause size drift. A size changed while resting becomes the next hover base. Destruction releases signals, tweens and the created sound.

Tower-preview rendering and target selection keep their existing behavior. The unpublished additional world-marker/preview changes from the previous turn were removed after the user confirmed that the existing tower preview already works. No server, cooldown, Reaper, datastore or GameController update is required for this batch.

## Verification

All 145 top-level test files pass. All seven runtime sources compile and whitespace checks pass.

Tests execute the actual button script, check consistency across all six copies, and cover authored parameters, exact size components, sound/stroke transitions, simultaneous mouse/key input, interrupted tweens, repeated cycles, idle resizing, module-folder compatibility, hidden buttons and cleanup. Hotbar coverage verifies held-state publication and cancellation without consuming an ability, alongside its existing ability/cooldown/input tests.

Roblox Studio is still needed to verify the appearance with the authored UI assets. Test a key hold with the cursor away from the button, moving the cursor on/off during the hold, releasing the key while still hovering, opening the upgrade panel and switching focus to chat.

Older unpublished loading/admission changes remain outside this batch.
