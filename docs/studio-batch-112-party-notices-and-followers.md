# Batch 112: Party notice recipients and automatic lobby followers

Update these three existing Lobby sources together. No new module, UI template, sound or Game-place update is required. The earlier unpublished Game admission changes are not part of this batch.

| Studio path | Type | Repository source |
|---|---|---|
| ServerScriptService.Matchmaking.SocialParty | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/Matchmaking/SocialParty.luau |
| ServerScriptService.Matchmaking.Service | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/Matchmaking/Service.luau |
| Existing MainGUI matchmaking controller | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/Matchmaking.client.luau |

## Notifications

- A successfully joining player is excluded from their own username Joined the Party notice. The existing destination-party members receive it through Notifications.Join.
- A successful invitation still confirms Invited username to the inviter, and now also sends inviterUsername Invited You to Their Party to the recipient through Notifications.Message.
- Actual party departures send username has Left the Party to the other former members, through the same Join template/sound. This covers PartyMenu Leave, guest matchmaking Leave, kicks, switching to a different party and disconnect cleanup. The departing player does not receive their own departure notice.
- Closing a matchmaking lobby while keeping the social party does not announce a party departure. When switching parties, the former members get Left and the new party's existing members get Joined; the switching player receives neither self-announcement.

These notices remain attached to existing PartyState snapshots and use the existing bounded animation, cleanup, sound and event-ID deduplication behavior. No additional remote, polling worker or datastore call is added.

## Matchmaking followers

The party leader's deliberate Create/Join action keeps its normal matchmaking UI behavior. Automatically included party members have Gui.Matchmaking hidden and receive MatchmakingNotice instead. Their other open party/profile UI is preserved. Clicking Notice.View deliberately opens LobbyView and closes the party/profile overlays. Roster refreshes do not close a matchmaking menu that the user has manually opened.

The server stores a per-player, per-lobby passive-entry marker in session memory and includes it in accepted state/Status responses. This avoids relying on whether the client's social-party snapshot arrived first. Accepting a party invitation into an already-open matchmaking lobby also uses passive entry. Markers are cleared on membership removal, lobby closure/expiry and player cleanup. They are presentation metadata and do not change host permissions or rewards.

If a fresher cached lobby update arrives before a yielding group join finishes attaching its members, the service now uses that cached snapshot when notifying the newly attached members. This prevents followers missing their initial notice because an older return value was dropped.

Joining somebody else's public/private lobby continues to bring the leader's whole party when space permits. The server's existing atomic capacity check and claim rollback remain in use. Insufficient space leaves the target roster unchanged, releases tentative claims and does not assign passive membership or move a subset of the party.

## Validation

All 136 top-level test files pass. The three runtime sources compile and whitespace checks pass. Updated execution coverage includes invite sender/recipient text, no self-join or self-leave notice, departure delivery, preserving a party on lobby close, full-group public joining and insufficient-room rollback, a newer-cache/join race, passive Status restoration, automatic Notice visibility, preserving other open UI, explicit View behavior, no forced close after manually opening matchmaking, and party leaders joining a different matchmaking host.

Check the authored UI in Studio with two to four clients: the leader's Create/Join should open their matchmaking view, while followers see Notice. Use View to open a follower's LobbyView. Confirm notifications appear only for the intended recipients. Source execution tests cannot verify the new UI scene's ZIndex or visual placement.
