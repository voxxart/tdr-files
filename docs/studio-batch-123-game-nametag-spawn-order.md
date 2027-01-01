# Batch 123 — Apply saved nametag styles before character parenting

Game place only:

| Action | Studio location | Type | Source |
| --- | --- | --- | --- |
| Update | ServerScriptService → Nametag | Script | Tower Defense R/ServerScriptService/Nametag.server.luau |

## Reproduced race

Roblox can fire Player.CharacterAdded before the character is parented into Workspace. With its profile and root already available, the nametag script builds the UI immediately. However, applyFlair calls getUI, whose old check rejected the rank label unless it was already a descendant of game.

That leaves the freshly built tag at the default style. Parenting the character afterward does not rerun applyFlair. The existing DataLoaded refresh also cannot help if it happened before this creation. This explains a concrete timing-dependent failure consistent with faster profile availability on matchmaking joins; the reported live percentages have not been measured locally.

The regression executes the actual Nametag script with a loaded profile and an unparented character, then parents that character. It fails against the previous runtime because the saved style and effect key are never applied.

## Fix

- Tag state records its owning character.
- getUI validates that the tag belongs to the player's current character and that the rank belongs to that tag. It no longer requires the character to have entered the DataModel before applying its saved appearance.
- Character creation rejects callbacks for departed players or obsolete characters before those callbacks can overwrite the active character marker.
- Styles, gradients, particles and effect keys are applied before the BillboardGui is revealed. Existing profile/root waiting, ghost handling, flair ownership checks and cleanup remain in place.
- No additional event connections, polling loops, remotes, profile reads or saves are added. Matchmaking, datastores and the Lobby renderer do not need changes for this fix.

## Verification

All 141 top-level test files pass, as does the explicit Game variant of the nametag-effects test. The runtime script compiles and whitespace checks pass.

Coverage includes CharacterAdded and existing-character bootstrap before parenting, ready/delayed profiles, string/legacy-list equipped flairs, regular/animated styles, delayed roots, profile-ready refresh, ghosts, valid/invalid equip requests, stale character callbacks, respawns, disconnects and script cleanup. Tests execute the source with mocked Roblox boundaries; live matchmaking/character replication still needs Studio or published-place verification.

After updating, test an equipped regular tag and an effect tag through repeated matchmaking teleports and ordinary joins, including multiple players and a respawn. Confirm the selected gradients/effects and level appear on the current character.

Older unpublished loading/admission changes are outside this batch.
