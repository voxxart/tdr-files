# Batch 108: Lobby parties and matchmaking integration

This feature is Lobby-only. Install all five sources together. No Game script, datastore schema, developer product, map index or reward source needs to change for lobby parties. The separate unpublished Game admission changes from Batch 107 are not required by this feature.

| Place | Action | Studio path | Type | Repository source |
|---|---|---|---|---|
| Lobby | Add | ServerScriptService.Matchmaking.SocialParty | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/Matchmaking/SocialParty.luau |
| Lobby | Update | ServerScriptService.Matchmaking.Service | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/Matchmaking/Service.luau |
| Lobby | Add | ReplicatedStorage.GameModules.PartyMenuUI | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/PartyMenuUI.luau |
| Lobby | Add | StarterGui.MainGUI.PartyController | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/PartyController.client.luau |
| Lobby | Update | Existing MainGUI matchmaking controller | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/Matchmaking.client.luau |

Name the new LocalScript **PartyController**, not Party: the existing UI Frame is named Party. Existing ShopServer already starts Matchmaking.Service, which starts SocialParty and creates ReplicatedStorage.PartyRequest and PartyState automatically. Do not add a second server bootstrap or replace the existing Matchmaking.Party module; that module still manages matchmaking lobby records.

## Authored UI paths

Gui below means the existing MainGUI ScreenGui.

| Path | Use |
|---|---|
| Gui.Party.Invite.Button | Opens PartyMenu on the Party page |
| Gui.Party.Template.Button.Icon | Cloned party-bar portraits; clicking any member opens PartyMenu |
| Gui.PartyMenu.Members.Members.Template | Cloned member cards |
| Member card: Portrait.Avatar | Roblox headshot |
| Member card: Level | LVL. followed by the player's level |
| Member card: PlayerName | Username; party leader yellow, other members white |
| Member card: Kick.Button | Visible only for the leader viewing another member |
| Gui.PartyMenu.Members.LeaveParty.Button | Visible only for guests; leaves their party and associated matchmaking lobby |
| Gui.PartyMenu.Players.None | Visible when no other players are in this server |
| Gui.PartyMenu.Players.Display.Template | Cloned server-player cards |
| Player card: UserName, Level, Avatar, Button | Username, LVL. level, headshot and Invite action |
| Gui.PartyMenu.Party.Button | Party page tab |
| Gui.PartyMenu.Invites.Button.TextLabel | Invites (pending count) |
| Each tab's Button.Stroke | Existing UIStroke changes between white and RGB 80,80,80; an existing UIStroke child is also supported |
| Gui.PartyMenu.InviteMenu.None | Visible when there are no pending invitations |
| Gui.PartyMenu.InviteMenu.InviteArea.Template | Invitation card; same Portrait.Avatar, Level and PlayerName fields as a member card |
| Invitation card: Accept.Button and Decline.Button | Accept/decline the invitation represented by that card |
| Gui.PartyMenu.Close.Button | Optional close control; a direct Close GuiButton also works |

Members, Players and an optional Friends frame belong to the Party page; they start selected. InviteMenu belongs to the Invites page. The menu starts closed. Templates stay hidden and are cloned/reused by user ID. Existing UIListLayout/UIGridLayout objects are preserved. A simple layout is added only when a list container lacks one; the party bar uses a horizontal layout and the other lists use vertical layouts.

## Party behavior

Every connected player starts as the leader of a solo party. Their own portrait exists immediately while the initial server snapshot loads. The server replaces provisional presentation with the authoritative membership. Members, portraits, levels, usernames, party-size attributes, Invite visibility and LeaveParty visibility update from state changes.

Parties contain at most four players and are session-only, with invitations to other players in the same Lobby server. Only the leader can invite or kick. Inviting an existing member, sending a second pending invitation to the same recipient or accepting without a valid server-held invitation is rejected. Pending invitations remain until answered or invalidated by a disconnect/party change. Decline removes the card and notifies the sender with an error. Kick removes the player, gives them their own solo party and shows the required error. They need a newly sent invitation to rejoin.

Accepting another invitation moves only the accepting player. If they led a different party, that old party dissolves and its other members become solo leaders. A leader leaving the server similarly returns their remaining members to solo parties and cancels outgoing invitations. A guest leaving the server only removes that guest. Levels update through existing leaderstats events. Server roster rows exclude the viewing player and update for arrivals, departures and levels while the Party page is open.

Errors reuse Gui.Messages or the existing Gui.Info.Errors area and Gui.Sounds.Error where available. No email, friend request, external message or Roblox friendship operation is sent.

## Matchmaking behavior

Only the party leader can create or manually join a matchmaking lobby for the party. The selected capacity must fit all party members: a two-person party can choose Duo, Trio or Squad; a four-person party must choose Squad. The creation UI disables smaller choices and corrects a selection if the party grows. Server validation enforces the same restriction independently of UI attributes.

Creation inserts every party member into one server-written lobby record and claims each membership before publishing it. The existing matchmaking updates open LobbyView for all included players and close their PartyMenu overlay. Joining a public/private lobby also brings the leader's party, only when everyone fits. Capacity checks and record changes are atomic; failures release claims and do not leave a partly joined group. Disconnects during yielding create/join operations trigger cleanup.

If a guest presses matchmaking Leave, they leave the lobby and the social party. If the leader leaves the lobby they host, that matchmaking lobby closes but the social party remains. If they joined somebody else's matchmaking lobby, leaving removes their party's members together and keeps the social party. Party-menu Leave and Kick also remove the affected guest from their matchmaking lobby, when present. A kicked social member is not automatically added back by later party lobby creation.

An invitation may be accepted into the leader's open matchmaking lobby if capacity permits. A player currently in a different matchmaking lobby must leave that lobby first. A matchmaking host must leave the lobby they host before accepting another party's invitation; this avoids a party-leader/match-host conflict that would leave neither player able to start. Party membership changes are locked while the matchmaking lobby is reserving or launching.

The existing matchmaking host permissions, private-code checks, profile cards, notice, browser, save-before-teleport and cross-server matchmaking behavior are retained. Social party state itself is local to the Lobby server and is not saved in playerData or carried into the Game place.

## Performance and validation

Party membership/invitations use server memory, with no additional datastore operations, periodic party poll or permanent animation loop. Updates target affected players. Roster subscriptions run only for the visible Party page; close/page switch/disabled GUI/teardown unsubscribe. Subscription tokens prevent an old UI instance from unsubscribing its replacement. Profile thumbnails use Roblox's cached rbxthumb URLs. Cards are reconciled by user ID; removed cards and callbacks are destroyed. Initialization and subscription retries are bounded. Remotes validate actor, role, target, invitation, capacity and current matchmaking state and are throttled. Group locks cover yielding matchmaking work, not just the player who clicked.

The new execution tests run the real SocialParty, matchmaking service and party UI. Coverage includes solo defaults, both invitation outcomes, duplicate/forged requests, four-player capacity, leader/member colors and controls, exact UI paths, tab strokes/counts, stable cards, empty server messages, kicks/re-invites, group create/join rollback, concurrent operations, disconnect races, leader-preserving lobby leave, party switching, launch locks, level/roster events, stale UI replies, subscription lifecycle, startup recovery and cleanup. Existing matchmaking tests also cover party-size selection and closing the party overlay on lobby entry.

All 135 top-level test files pass and all five Lobby runtime sources compile. This was also verified in an isolated checkout of published code with only the Lobby party feature and its tests applied; it does not depend on the earlier unpublished Game changes. The existing reward test expectations were aligned with the already-published Datastore payout changes; this feature does not change payout logic. Check the authored UI layout with two to four clients in Studio and confirm Accept/Decline are inside each invitation template as listed above. The actual new UI scene is not included in this source checkout, so its visual appearance needs that Studio check.
