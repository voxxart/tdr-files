# Batch 113: Lobby profile-card layout, loss count and self-hover color

Update these four existing Lobby scripts together. No new runtime script, datastore migration or Game-place update is required. The earlier unpublished Game admission changes are outside this batch.

| Studio path | Type | Repository source |
|---|---|---|
| StarterPlayer.StarterPlayerScripts.ProfileCards | LocalScript | Tower Defense R (Lobby)/StarterPlayerScripts/ProfileCards.client.luau |
| Existing MainGUI matchmaking controller | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/Matchmaking.client.luau |
| ServerScriptService.ShopServer | Script | Tower Defense R (Lobby)/ServerScriptService/ShopServer.server.luau |
| ServerScriptService.Matchmaking.Service | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/Matchmaking/Service.luau |

## New UI paths

The renderer supports MainGUI.ProfileCard directly, the new ProfileCard inside the existing MainGUI.PlayerProfileCard container, and the new layout directly inside a root still named PlayerProfileCard. Matchmaking resolves the same outer visibility container, preserving the existing profile-view/return handoff.

Below, Card means the Frame containing PlayerInfoArea and Close:

| Path beneath Card | Display |
|---|---|
| PlayerInfoArea.PlayerName | Username followed by 's Profile |
| PlayerInfoArea.Level | Lvl. followed by the level |
| PlayerInfoArea.PlayerIcon.Icon | Roblox headshot ImageLabel |
| PlayerInfoArea.DetailedStats.InviteArea.Wins.Label | Total wins |
| PlayerInfoArea.DetailedStats.InviteArea.Loses.Label | Loss count |
| PlayerInfoArea.DetailedStats.InviteArea.EasyWins.Label | Easy wins |
| PlayerInfoArea.DetailedStats.InviteArea.NormalWins.Label | Normal wins |
| PlayerInfoArea.DetailedStats.InviteArea.HardWins.Label | Hard wins |
| PlayerInfoArea.SelectedTowers | Existing six-slot layout, icons, skins, prices and category strokes |
| Close | Standalone GuiButton; a Close frame containing Button also works |

Stat Label fields show the numeric count, with missing values displayed as zero. SelectedTowers behavior and authored layout are retained. Existing colors, layout objects, sizing and decorative images remain authored UI properties.

The old PlayerMapIndex renderer, map module dependency, OpenMapIndex control, old WinsArea/Amount fields, LevelCount, PlayerIcon.ImageLabel and CloseArea.Button paths are removed from the profile renderer. No map-index controls are required for startup or profile opening. The player's own separate MapIndex menu and stored progress are unaffected.

## Loss data and profile access

The public local-player projection and the matchmaking cross-server profile projection now include Loses. They read playerData.Loses when present, falling back to the existing saved playerData.Losses field and then zero. An explicit Loses value of zero remains zero. This is read compatibility only: the scripts do not rename counters, reset saved data or change defeat/reward tracking.

CompletedMaps and HighestWaves are removed from public profile projections because the redesigned cards no longer display other players' map indexes. Normal player data retains those fields. The existing membership restrictions for cross-server profiles remain in place.

## Highlight and refresh behavior

Hovering the local player's character uses OutlineColor RGB 70,70,70. Other players retain their existing Highlight defaults, and FillTransparency remains 1. Hover reuses the existing highlight while its character is unchanged and rebinds if that character respawns.

The existing visible-card one-second refresh now updates stats as well as changed loadouts; no new worker, periodic thumbnail request or datastore call is added. Initial loadout data is drawn before the asynchronous headshot finishes. Request/selection checks prevent old avatar, open-profile or refresh responses from overwriting a newer selection or a closed card. Closing clears selected-player metadata, and script teardown closes the card, removes its highlight and disconnects its callbacks.

## Validation

All 137 top-level test files pass; all four runtime sources compile and whitespace checks pass. The new full-renderer execution test omits every old map-index UI dependency and runs direct, nested and legacy-root-name variants. It verifies all five stat labels, Loses/Losses compatibility, local/cross-server projections, unchanged six-slot skin/price/category rendering, self/other hover and respawn, PC/touch input, visible-only refresh, external closure, late RPC/headshot rejection and cleanup. The existing cross-server matchmaking test also verifies loss data reaches profile snapshots.

Check the authored card in Studio, including Close, PlayerIcon.Icon, the five stat Label children and selected-tower spacing. This repository stores source scripts rather than the new UI scene, so the screenshots' visual placement still requires that Studio check.
