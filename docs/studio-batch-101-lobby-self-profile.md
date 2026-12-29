# Batch 101: View your own Lobby profile card

**Lobby only. No game-place changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | StarterPlayer.StarterPlayerScripts.ProfileCards | LocalScript | Tower Defense R (Lobby)/StarterPlayerScripts/ProfileCards.client.luau |

Players can click their own visible character on desktop or tap it on mobile to open the existing PlayerProfileCard. Their own character receives the same local hover highlight as other players. The card uses the existing server profile endpoint for wins, level, mode wins, equipped towers and map progress; it already supports requesting the caller's own profile. No server or data changes are needed.

Roblox Mouse.Target skips the local character, so removing the two self-profile guards alone would not enable desktop selection. Both desktop and mobile now use a shared camera ScreenPointToRay query that includes all player characters and excludes only camera descendants. It reuses one RaycastParams object, respects world occlusion and handles parts inside nested cosmetic models. Desktop clicks resolve their target at click time rather than relying on a stale hover highlight.

Mouse input consumed by UI and processed touch taps are ignored. Keyboard and other mouse buttons cannot open the card. Existing close, map-index toggling, other-player viewing and matchmaking-member profile behavior remain in place. No UI assets, new remote, datastore call, timer or per-frame loop is added.

Validation: the LocalScript compiles and whitespace checks pass. A temporary execution fixture ran the actual targeting/hover/open/close/input handlers and existing server profile endpoint, covering self/other desktop and mobile views, nested cosmetics, highlights, live stat text, processed-input filtering, fresh click targets, walls, missing/replaced cameras and matchmaking-member opening. No persistent regression test was added for this small UI interaction change. Confirm avatar clicking with the live Lobby camera in Studio.
