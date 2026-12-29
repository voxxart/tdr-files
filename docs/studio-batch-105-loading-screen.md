# Batch 105: Loading screen, progress and diagonal exit

This batch adds the custom loading UI to the Game place. The combined list below includes all Batch 104 loading fixes so they can be installed together. Batch 104 was published as a3211be; this batch extends those changes.

| Place | Action | Studio path | Object type |
|---|---|---|---|
| Game | Add (104) | ServerScriptService.Simulation.ProfileLoader | ModuleScript |
| Game | Add (104) | ServerScriptService.Simulation.PlayerReadiness | ModuleScript |
| Game | Add (105) | ReplicatedStorage.GameModules.LoadingScreen | ModuleScript |
| Game | Update (104) | ServerScriptService.Datastore | Script |
| Game | Update (104) | ServerScriptService.OnPlayerAdded | Script |
| Game | Update (104) | ServerScriptService.Main | Script |
| Game | Update (104) | ServerScriptService.Main.Round | ModuleScript |
| Game | Update (104) | ServerScriptService.Simulation.WaveState | ModuleScript |
| Game | Update (104) | ServerScriptService.Nametag | Script |
| Game | Update (104+105) | StarterGui.GameGui.GameController | LocalScript |
| Game | Update (104) | StarterPlayer.StarterPlayerScripts.NametagEffects | LocalScript |
| Game | Update (104) | ReplicatedStorage.GameModules.NametagEffects | ModuleScript |
| Lobby | Update (104) | ServerScriptService.ElevatorManager | Script |
| Lobby | Sync shared copy (104) | ReplicatedStorage.GameModules.NametagEffects | ModuleScript |

Sources follow those paths beneath `Tower Defense R/` and `Tower Defense R (Lobby)/`. Main's Script source is `Main/init.server.luau`. Script, LocalScript and ModuleScript file suffixes are `.server.luau`, `.client.luau` and `.luau` respectively. [Batch 104](studio-batch-104-game-loading-and-nametag-readiness.md) has exact repository filenames and the detailed loading/nametag changes.

## UI setup

Use the authored Frame `StarterGui.GameGui.LoadingScreen`. Set it Visible in Studio so it appears as soon as the GUI is cloned; GameController also shows it before waiting for game/data loading. Keep it above the HUD using the authored ZIndex settings. This is an in-game loading overlay; it can appear once the GameGui has replicated to the client.

- `LoadingScreen.LoadingBar.Background.progress`: TextLabel displaying `0%` to `100%` with no decimals.
- `LoadingScreen.LoadingBar.Background.Bar`: GuiObject whose X scale fills from 0 to 1. `LoadingScreen.LoadingBar.Bar` is also supported if the fill is alongside Background.
- Bar's authored Y scale/offset are preserved. No size-changing stroke or additional UI layout is created.

The module and Frame can both be named LoadingScreen because they are in separate locations. No additional LocalScript inside the overlay or manually created remote is required. If the optional overlay is absent, startup and the ready handshake still work.

## Progress and completion

Progress reflects completed startup milestones: 0% initially, 25% after game loading, 60% after saved data is loaded, 90% after the existing HUD initialization, and 100% once the current living character's root and match stat objects are available. It is a milestone indicator, not a downloaded-byte percentage. It never moves backwards and does not invent progress while a datastore read is still pending.

At 100%, the overlay holds briefly (0.12 seconds) and wipes away over 0.75 seconds, clearing the top right first and finishing at the bottom left. GameController sends PlayerLoaded only after that exit completes, so the server's 20-second countdown cannot start because of this player while their loading screen is still covering the game. Another already-ready player can still start the server's existing countdown; readiness continues to require at least one player rather than the whole party.

The wipe uses a shared tween driving temporary UIGradient masks on existing visible GuiObjects and enabled UIStrokes. Gradient properties are restored afterward, created gradients are destroyed, and the original LoadingScreen is hidden. Existing strokes are reused. It uses no cloned screen, duplicated UI trees, permanent frame worker, extra datastore operation or asset-wide preload. Repeated completion does not run a second wipe; teardown cancels its tween, restores gradients, disconnects its signal and destroys temporary objects. Respawning does not replay the loading screen after completion.

## Validation

All 133 top-level test files pass; both changed runtime sources compile and whitespace checks pass. The new execution test covers whole-number, monotonic progress, bar height preservation, starting from an authored zero-width bar, 100% completion, directional clearing, existing gradients/strokes, repeated completion, cancellation and missing/zero-sized overlays. The startup integration test checks game/data progress gates, readiness after the wipe and cancellation for obsolete characters. Existing profile, countdown, teleport, nametag, quest, reward and wave tests remain passing.

The authored UI is not present as a Roblox scene in this checkout. Confirm its ZIndex, exact Bar/label locations and diagonal wipe appearance in Studio or a published test server.
