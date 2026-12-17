# Batch 78: Lobby party notice

**Lobby place only.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.MatchmakingNoticeUI | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/MatchmakingNoticeUI.luau |
| Update | MainGUI.MatchmakingController | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/Matchmaking.client.luau |

MatchmakingController is a LocalScript inside the normal MainGUI ScreenGui, alongside the Matchmaking frame. Keep the script name distinct from the frame. Update the existing LocalScript from the repository path above, preserving the same placement used for the current matchmaking installation.

## Existing UI used

The notice is the sibling **MainGUI.MatchmakingNotice** from the supplied screenshot. It uses:

- **Icon** — ImageLabel/ImageButton for the selected map image.
- **MapName** — TextLabel showing `Map (Nx Rewards)`, using the same reward calculation as the public lobby cards.
- **Gamemode** — TextLabel showing the selected mode, such as `HARD MODE`.
- **PlayerCount** — TextLabel showing the current count and maximum, such as `2/4`.
- **View** — ImageButton (or a frame containing Button) that reopens Matchmaking.LobbyView.
- **TeleportNotice** — Frame displayed during party reservation/teleport launch while the main matchmaking menu is closed.

If the notice also has RewardMultiplier/RewardMutliplier or Difficulty labels, these receive the matching reward value and map difficulty. No additional GUI nodes are created by the controller.

The Start label is found under **MainGUI.Matchmaking.LobbyView.Options.Start**, including a TextLabel inside TextArea or a native TextButton. Its original authored text is restored after a failed launch or when party state clears.

## Behavior and cleanup

Party membership is required for the notice. It appears for either the host or a member whenever MainGUI.Matchmaking.Visible is false, and hides whenever that menu is visible. Closing the menu does not leave the party. Map image, reward multiplier, mode and player count follow accepted party snapshots. The View button opens the party view and safely closes a loadout profile if one is being viewed.

The host's Start click immediately displays **Teleporting..** and disables repeated Start interactions. The existing server's Reserving/Launching snapshots make every party member's visible notice show TeleportNotice, including members in other lobby servers. A successful RPC arriving before the state push retains the pending display; a failed launch restores the normal label/state. Main matchmaking visibility still hides the notice during launch, and closing the menu reveals the current launch state again.

Leaving, being kicked, disbanding, or a closed party clears the stored party/pending references, hides both notice frames, and clears displayed metadata. Existing version guards reject stale updates after a kick or leave. New membership starts fresh. Script destruction disconnects the visibility/View listeners and restores the Start label and button properties.

This feature uses the current MatchmakingState stream and root visibility signal. It adds no polling loop, frame updates, remotes, MemoryStore reads, or server changes. No game-place scripts change.

## Verification

The new integration test executes the actual notice module, party-state acceptance, lobby rendering, visibility/profile handlers and Start click handler. It covers both party roles; map/reward/count updates; closed/open menu; View/profile return; optimistic and server launch states; RPC/state ordering; failed reservations; rejected member Start clicks; kick/leave/rejoin/stale updates; no extra requests; and complete listener/reference cleanup. Existing lobby/browser tests also pass. In Studio, test with host and member clients and a real cross-server launch.
