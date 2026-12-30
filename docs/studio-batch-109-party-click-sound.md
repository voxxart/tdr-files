# Batch 109: Party button click sound

Update **Lobby → ReplicatedStorage.GameModules.PartyMenuUI** (ModuleScript) from `Tower Defense R (Lobby)/ReplicatedStorage/GameModules/PartyMenuUI.luau`.

Party-bar Invite and portrait buttons, Party/Invites tabs, player Invite, Accept, Decline, Kick, LeaveParty and Close play the existing **MainGUI.Sounds.Click** Sound locally. Each valid activation restarts that same sound from TimePosition 0. No sound clones, server messages or additional update loop are created.

The shared activation handler retains each button's existing action and connection cleanup. Disabled/non-interactable controls, ignored busy mutation requests and automatic UI/state changes do not play Click. Missing or incorrectly typed Click objects are skipped without blocking navigation. The separate existing Error sound remains in use for errors.

The party UI execution check passes with once-per-button sound assertions, rapid-click restart, disabled/busy guards, missing sound handling, silent initialization and teardown cleanup. The existing social-party/matchmaking integration check also passes. PartyMenuUI compiles and whitespace checks pass. No other runtime script needs updating for this batch.
