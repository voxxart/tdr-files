# Batch 102: Checkmarks for map and modifier selections

**Lobby only. No game-place changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | StarterGui.MainGUI.Matchmaking | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/Matchmaking.client.luau |

Each selectable card in Matchmaking.MatchmakingMenu.Selection.MapFrame and ModifierFrame can contain an ImageLabel named Check as a direct child of the option frame.

The selected map's Check is visible; choosing another map hides the previous check and shows the new one. Modifier checks track each selected modifier independently. Toggling a modifier off hides only its check. Choosing None clears all modifier checks and checks None itself. None is also checked when no modifiers are selected by default.

The existing creation render/reset path updates the labels on initial setup, votes, toggles, reopening and Cancel/new-creation resets. Existing settings highlights, modifier strokes, reward previews, selection closing and server validation remain in place. No new map stroke or check object is created. Cards without a valid Check ImageLabel are safely ignored.

Check references are resolved once alongside existing button bindings. Updates only toggle Visible during existing selection renders; no new event connection, remote, timer, per-frame loop or hierarchy scan is added to the render path.

Validation: the client compiles, whitespace checks pass, and the existing matchmaking binding and UI tests pass. A temporary execution fixture additionally exercised real choice collection, rendering and click handlers with Check ImageLabels, covering map switching, simultaneous modifiers, individual deselection, None, reopening/reset and missing-check compatibility. Verify the authored ImageLabel placement/appearance in Studio.
