# Batch 104: Game data loading, nametag recovery and ready-player countdown

Install the Game changes together: the updated Round and Datastore require the two new Simulation modules, and the startup gate requires the updated GameController acknowledgement. Include the Lobby changes for the shared effect fixes and legacy elevator save handoff.

| Place | Action | Studio path | Type | Repository source |
|---|---|---|---|---|
| Game | Add | ServerScriptService.Simulation.ProfileLoader | ModuleScript | Tower Defense R/ServerScriptService/Simulation/ProfileLoader.luau |
| Game | Add | ServerScriptService.Simulation.PlayerReadiness | ModuleScript | Tower Defense R/ServerScriptService/Simulation/PlayerReadiness.luau |
| Game | Update | ServerScriptService.Datastore | Script | Tower Defense R/ServerScriptService/Datastore.server.luau |
| Game | Update | ServerScriptService.OnPlayerAdded | Script | Tower Defense R/ServerScriptService/OnPlayerAdded.server.luau |
| Game | Update | ServerScriptService.Main | Script | Tower Defense R/ServerScriptService/Main/init.server.luau |
| Game | Update | ServerScriptService.Main.Round | ModuleScript | Tower Defense R/ServerScriptService/Main/Round.luau |
| Game | Update | ServerScriptService.Simulation.WaveState | ModuleScript | Tower Defense R/ServerScriptService/Simulation/WaveState.luau |
| Game | Update | ServerScriptService.Nametag | Script | Tower Defense R/ServerScriptService/Nametag.server.luau |
| Game | Update | StarterGui.GameGui.GameController | LocalScript | Tower Defense R/StarterGui/GameGui/GameController.client.luau |
| Game | Update | StarterPlayer.StarterPlayerScripts.NametagEffects | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/NametagEffects.client.luau |
| Game | Update | ReplicatedStorage.GameModules.NametagEffects | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/NametagEffects.luau |
| Lobby | Sync shared copy | ReplicatedStorage.GameModules.NametagEffects | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/NametagEffects.luau |
| Lobby | Update | ServerScriptService.ElevatorManager | Script | Tower Defense R (Lobby)/ServerScriptService/ElevatorManager.server.luau |

## Profile loading and teleport handoff

The previous startup listeners could miss players already present while dependencies were loading. Datastore, stat initialization and Main now connect listeners and process existing players, with duplicate initialization guards. A later arrival cannot start a second match or replace its status message.

ProfileLoader uses uncached GetAsync reads, waits for available read budget, and backs off with jitter on failures. It allows ten read attempts with a 90-second retry/budget-wait deadline. Roblox requests already in progress cannot be cancelled, so an individual yielding request may run beyond that deadline. Successful nil results must be confirmed by a second uncached read before initializing a new account. Errors or unexpected data types never create replacement profiles. Missing fields in successfully loaded older profiles are filled without replacing their existing values.

Datastore publishes DataLoaded only after profile initialization and the existing wallet/crate/timescale setup. DataLoadState reports Loading, Loaded or Failed. Failed attempts log the user ID, attempt and Roblox error; exhausted failures still kick safely instead of allowing play with fabricated data. No profile reset or additional save loop is introduced.

Legacy ElevatorManager now awaits ShopServer.SavePlayerData before teleporting each player. Failed or missing saves use the existing teleport-failure cleanup. The batch and membership are checked again after yielding saves so cancelled batches and departed players cannot teleport. Matchmaking already awaited its profile save and retains that behavior.

## Startup countdown

PlayerReadiness creates Events.PlayerLoaded automatically. No manual remote creation is required. GameController waits for game loading and DataLoaded before its existing data-dependent initialization, then acknowledges its current character after HUD listeners are installed and character/stat objects exist. The server validates its own player data, current living character, root part, Cash, Kills and PlacedTowers; client arguments cannot mark another player ready.

The round waits for at least one ready player before map/mode preparation and before starting the match. The pre-wave countdown is now 20 real seconds, independent of timescale. It displays 00:20 through 00:00. If the last ready player disappears, it clears and restarts with a full 20 seconds when someone becomes ready. Respawned characters need a fresh acknowledgement. It does not wait for every party member or preload every game asset.

Readiness polling exists only during startup; character acknowledgement workers finish or cancel when their character changes. There is no added permanent frame loop. WaveState also avoids a floating-point ceiling artifact that could display 01:01 for a nominal 60-second deadline.

## Nametags

Nametag waits for saved profile data and the current character's root without silently giving up after five seconds. It applies the saved style before revealing the BillboardGui and refreshes an existing tag on DataLoaded. Respawn/disconnect cancellation and existing flair ownership checks remain in effect.

The Game client rebinds tagged effect labels when they return to the hierarchy after streaming/reparenting. The shared effect module restores source text when unbound without a parent and retries transient font-measurement failures up to four attempts with backoff. It retains one shared animator and its existing visibility/distance throttles. Authored Nametags definitions and effect enablement are unchanged.

## Validation

All 132 top-level test files pass, plus the explicit Game nametag-effects variant. All 13 runtime sources compile and whitespace checks pass. The two shared effect module copies are byte-identical.

Execution coverage includes recovery beyond the old five-read limit, late handoff data, nil confirmation, failed reads never becoming defaults, empty read budget, disconnect cancellation, existing-player startup, single-match initialization, HUD readiness/cancellation, server readiness validation, exact 20-second timing, ready-player loss/reset, delayed root parts, saved flair refresh, effect reparenting and font retry, save-before-teleport and failed/cancelled elevator batches. Existing wave, hidden-wave, quest, crate and currency tests also pass.

Live Roblox datastore availability and visual replication cannot be reproduced by these local mocks. After installation, test repeated Lobby-to-Game teleports with saved regular/effect nametags, multiple clients, delayed joining and respawns. Confirm the counter remains blank until a player is ready, then starts at 00:20. If a live profile still exhausts its retries, server Output now includes the underlying datastore errors needed to diagnose it.
