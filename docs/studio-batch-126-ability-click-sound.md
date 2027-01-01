# Batch 126 — Click feedback when activating abilities

Game place only:

| Action | Studio location | Type |
| --- | --- | --- |
| Update | ReplicatedStorage → GameModules → AbilityHotbar | ModuleScript |

The shared activation path plays the existing GameGui.Sounds.Click Sound once after a locally valid ability activation request. This covers the six hotbar abilities, their corresponding upgrade buttons and their assigned keybinds. Gunslinger plays it when entering its existing bounty aiming flow.

Holding a key, previewing a tower, cancelled key holds and locally rejected requests do not play the activation Click. The supplied button-hover sound remains separate. No sound instance, sound asset, remote or polling loop is added. If the Click sound is absent, ability use still works.

The actual hotbar regression passes, including exactly one Click per valid mouse/hotkey activation, no Click for cancelled/blocked input, and graceful handling of a missing sound. The runtime source compiles and whitespace checks pass.

Older unpublished loading/admission changes remain outside this batch.
