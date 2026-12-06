# Batch 69: Matchmaking creation and party lobbies

Both the **Lobby** and **game** place change. This batch implements creation, party presentation, and launching. The public browser and code-entry UI are the next phase; their server join endpoints are ready, but no browser UI is populated in this batch.

## Lobby installation

| Action | Studio path | Object type |
|---|---|---|
| Add | ReplicatedStorage.GameModules.MatchmakingConfig | ModuleScript |
| Add | ServerScriptService.Matchmaking | Folder |
| Add | ServerScriptService.Matchmaking.Party | ModuleScript |
| Add | ServerScriptService.Matchmaking.Service | ModuleScript |
| Update | ServerScriptService.ShopServer | Script |
| Update | StarterPlayer.StarterPlayerScripts.ProfileCards | LocalScript |
| Add | MainGUI.MatchmakingController | LocalScript |

Use `StarterGui/MainGUI (THIS IS A SCREENGUI)/Matchmaking.client.luau` for **MatchmakingController**. Give the script that distinct name so it does not collide with the existing **Matchmaking Frame**. Keep the latest ShopSystem; its existing menu-opening logic is preserved. Existing Lobby ReplicatedStorage.MapIndex remains unchanged.

The service creates ReplicatedStorage.MatchmakingRequest (**RemoteFunction**) and MatchmakingState (**RemoteEvent**). ProfileCards and MatchmakingController share MainGUI.OpenMatchmakingProfile (**BindableEvent**), created automatically.

## Game installation

| Action | Studio path | Object type |
|---|---|---|
| Add | ReplicatedStorage.GameModules.MatchmakingConfig | ModuleScript |
| Add | ReplicatedStorage.MapIndex | ModuleScript |
| Add | ServerScriptService.Simulation.MatchmakingAdmission | ModuleScript |
| Update | ServerScriptService.Main.Round | ModuleScript |
| Update | ServerScriptService.Datastore | Script |
| Update | StarterGui.GameGui.GameController | LocalScript |

Keep MatchmakingConfig identical in both places. GamePlaceId is **133424924811251**, copied from the existing Lobby elevator destination. Both places must belong to the same experience for shared MemoryStore/Messaging records. Install both halves before testing launches.

## UI paths

Inside the existing MainGUI.Matchmaking Frame:

- SelectionScreen.Options.Create.Button opens MatchmakingMenu; Options.Lobbies.Button opens LobbyViewer (browser implementation deferred).
- MatchmakingMenu.Settings.Visibility.Options has Public and Private; MaxPlayers.Options has Solo, Duo, Trio and Squad; Gamemode.Options has Casual, Easy, Normal and Hard. Each option contains Button. A separate white UIStroke named MatchmakingSelection marks the local selection.
- MatchmakingMenu.MapInfo.ChooseMap.Button opens Selection.MapFrame. Each map-name frame contains Vote (a GuiButton, or a frame containing Button).
- MatchmakingMenu.MapInfo.ModifierSelection.Button opens Selection.ModifierFrame. Modifier-name frames use Vote in the same way; multiple modifiers can be selected. Each selection closes Selection. Modifier IDs are the keys in MatchmakingConfig.Modifiers. Unknown options, including EXPWeekend, cannot be selected manually; the existing automatic XP-weekend system is retained.
- MatchmakingMenu.MapInfo has MapImage, MapName, Difficulty and RewardMultiplier. Difficulty always shows the selected **map's difficulty**, with its corresponding gradient. LobbyView.MapInfo also has a separate Gamemode label.
- MatchmakingMenu.Options.Cancel.Button resets to Public / Squad / Normal / first MapIndex.MapNames entry / no modifiers and returns home. Create.Button submits the settings.
- LobbyView.MapInfo.Modifiers contains the named modifier frames and shows the enabled selections.
- LobbyView.PlayerArea.Template contains PlayerIcon (ImageLabel with UIStroke and Close ImageButton), Lvl, PlayerName, Loadout (button or frame containing Button) and MissingPlayers. LoadoutButton is also accepted as a name.
- LobbyView.Options has Leave.Button and Start.Button. Only the host sees Start; the server independently enforces host permissions. A member leaves individually; the host's Leave disbands the party.
- LobbyView.PrivateLobbyCode has StateChange (GuiButton, or frame containing Button), Hidden and Visible images within StateChange, and CodeArea.Text. Codes begin hidden and public parties have no code.

Template clones are Player1–Player4 at (0,.05), (.52,.05), (0,.5), (.52,.5), up to the selected capacity. Empty slots hide normal content and show MissingPlayers with its artwork. Occupied slots show cached Roblox headshots, levels and display names; the host gets “(Host)” and a yellow icon stroke. Other member colors stay fixed after joining. Host hover reveals another member's kick button. Loadout opens the existing PlayerProfileCard and restores matchmaking when that card closes.

## Shared records and launch behavior

Parties use MemoryStore records with 180-second leases, renewed every 25 seconds. A member missing heartbeats for 90 seconds is removed; a missing host closes the party. One MessagingService subscription per Lobby server pushes changes; heartbeat version checks recover missed notifications. No frame loop or datastore polling is added. Public profile snapshots refresh with the heartbeat and expose only the same public fields as existing profile cards.

Capacity includes the host. Party IDs cannot bypass private-code checks. Membership claims prevent joining a different party concurrently. Create, join, leave, kick and launch are server validated; membership changes use atomic MemoryStore updates. Actions lock while a party is reserving/launching. Server reservation details stay server-side.

Start creates one reserved game server, saves each member's loaded profile, and sends all members—across Lobby servers—to its same access code. TeleportData contains only a lookup token. The destination checks the server-written ticket, reserved-server ID and roster, waits up to 60 seconds for the full party and loaded data, then bypasses old map/modifier/mode voting. Normal elevator/direct joins retain the old voting flow. Teleports retry up to three times; failed assembly or unavailable assets returns players to the Lobby and releases the party membership.

Map rewards are .75 / .90 / 1 / 1.1 / 1.2 / 1.5 for Very Easy through Nightmare. Modifier bonuses are **added** to the map multiplier and the result is clamped at zero. Existing modifier reward values are retained; HalfCash, Inflation and NoWaveReward currently have no explicit payout bonus in the existing policy, so their configured bonus is 0. Edit MatchmakingConfig in both places if those should have different bonuses. The server payout and queued-match endscreen use this combined multiplier. Existing reward-reducing modifier win restrictions remain enforced.

## Casual and game assets

Casual is a separate accepted mode and is never changed into Easy/Normal/Hard. Because its gameplay does not exist yet, attempting to launch it currently returns the party to the Lobby with a clear message. When adding Casual, provide ServerStorage.Modes.Casual and a ModuleScript named ServerScriptService.Main.CasualWaves returning `{Count=<positive integer>, Spawn=function(wave,map,scopedMob) ... end}`. Spawn uses `scopedMob.Spawn` like existing wave functions. Add Casual payout rules when implementing that mode's economy.

The selected map must exist in ServerStorage.Maps and the mode in ServerStorage.Modes. Each chosen modifier must exist as a BoolValue under Workspace.Info.Modifiers using its configured Name (for example MoreHP maps to “Double HP”). Missing assets return the party instead of starting with different settings.

## Verification

Automated tests execute settings validation, map/modifier rewards, capacity, host permissions, private access, cross-server state/kicks/profile access, shared reservation launch, duplicate launch prevention, destination ticket/roster checks, data readiness, empty-slot artwork, colors, invite-code state and menu labels. The existing regression suite also passes.

Live Roblox validation is still required: test private-code and public joins once the next UI phase is wired, members in two Lobby servers, host departure/kick, profile cards across servers, teleport retries, unavailable Casual, all installed modifiers and selected-map startup. Roblox TeleportService cannot be validated end to end with the local Luau runner; use a published test experience for actual cross-server launches.

## Creation-menu binding fixes

Update the Lobby **MatchmakingController LocalScript**, and the **MatchmakingConfig ModuleScript in both Lobby and game**. No other game scripts change in this follow-up.

The size card named `Sqaud` now resolves to the server's canonical `Squad` (four players). `Squad` and `Squads` are also accepted UI names; the client always sends `Squad`. Difficulty displays the map difficulty regardless of the selected gamemode. The rewards label can be named `RewardMultiplier` or `RewardMutliplier`, and refreshes on map/modifier changes.

Bindings recognize display names such as `Death Wish`, `Double HP`, `Generous Farms` and `Reduced Placement`, as well as compact IDs. Both Vote and Button controls are supported, including cards grouped inside another frame. Modifier highlights and LobbyView icons use the same lookup. `None` clears all selections.

The available choices in the supplied screenshot are now recognized: Death Wish, Double HP, Extra Lives, Generous Farms, Inflation, Last Life, More Starting Cash, Reduced Placement and None (clear selection). Extra Lives uses its existing **-0.4** reward bonus. Attrition, Recession and Supercell are unimplemented placeholders, per the user's clarification; they are not selectable or accepted by the server. Their gameplay and reward values are left for their implementation.

## In-game modifier icons follow-up

**Game only:** update `StarterGui.GameGui.GameController` (**LocalScript**). No Lobby changes or new objects are required.

The modifier display now reads current Workspace.Info.Modifiers BoolValues immediately, so matchmaking selections made before the LocalScript starts still show. It continues listening for value changes and handles late-added flags/icons and removed flags. Compact and spaced icon names are matched, including MoreHP → Double HP; Extra Lives, More Starting Cash, Inflation and other matching modifier icons are included. The container is shown when a badge is active, including the existing EXP-weekend badge. The existing EXPWeekendIndicator remains responsible for that badge's own visibility. No polling or server modifier/gameplay changes are added.
