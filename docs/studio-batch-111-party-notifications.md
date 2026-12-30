# Batch 111: Animated party notifications

Install these three Lobby sources together. No Game-place update is required, and the earlier unpublished Game admission edits are not needed for this feature.

| Action | Studio path | Type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.PartyNotifications | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/PartyNotifications.luau |
| Update | ReplicatedStorage.GameModules.PartyMenuUI | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/PartyMenuUI.luau |
| Update | ServerScriptService.Matchmaking.SocialParty | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/Matchmaking/SocialParty.luau |

## Authored UI and sounds

Use the new MainGUI.Notifications frame, containing these template Frames. Each template needs a direct child TextLabel named Main. The controller hides the templates and clones them for live notices. Set them hidden in Studio as well to avoid a flash before scripts initialize.

| Template | Main text | Sound under MainGUI.Sounds |
|---|---|---|
| Notifications.Join | username Joined the Party | Join |
| Notifications.Message | Invited username | Join |
| Notifications.Error | Error: Already an Outgoing Invite | Error |
| Notifications.Error | Error: username is Already in Party | Error |
| Notifications.Error | username Declined Your Party Request | Error |

Username is the player's Roblox Name, consistent with the party menu. Message uses Join for the same confirmation behavior requested for Join. Existing Click sounds remain on button activation. Sound instances are reused locally and restarted from TimePosition 0; no sound clones are created.

Keep Notifications above the other UI and give it room to display notices. Authored UIListLayout/UIGridLayout objects are preserved; when absent, a vertical UIListLayout with six-pixel padding is created. Authored notification sizes, colors, gradients, text styles and strokes are preserved. A temporary CanvasGroup slot fades the entire cloned template while the content slides within it, avoiding a conflict with list positioning.

## Events and exact messages

A successful server invitation publishes the Invited username confirmation only to its sender. A successful acceptance publishes username Joined the Party to the members of the destination party, including the joining player. Routine snapshots, level/roster refreshes and initial solo-party setup do not announce joins. Members left behind in a different party do not receive the destination party's join notice.

Declining an invitation publishes username Declined Your Party Request to the inviter. These notices are attached to existing PartyState snapshots; no additional remote or periodic network worker is added. Each server notice carries an event ID, and the client keeps a bounded 64-ID history so duplicate delivery does not replay a notice or sound.

Leader-owned player-row buttons stay clickable for existing members and pending invitations so an attempted invitation can display the requested error. These two cases are handled locally without resending a request. Guests' invite buttons remain disabled. The server independently returns the same exact messages if a stale client does send a duplicate/member request. Capacity, invitation ownership, leader permissions and launch locks are unchanged.

Other party errors, including kicks or capacity errors, also use Notifications.Error. If that template or its Main label is missing, existing Messages/Info.Errors behavior remains available as a fallback.

## Animation and cleanup

Notices fade and slide upward into place over 0.22 seconds, remain for three seconds, then fade and slide out over 0.18 seconds. At most five notices are active. A sixth removes the oldest and cancels its timer/tweens immediately. Expiry, replacement of the Notifications frame and controller teardown also destroy temporary slots and cancel associated work. Authored templates and layouts are preserved; only a controller-created layout is removed on teardown.

There is no permanent frame loop, per-toast network request or datastore call. Animation uses TweenService and bounded cancellable timers. Missing optional notification UI does not block party functionality.

## Validation

All 136 top-level test files pass. The three runtime sources compile and whitespace checks pass. Execution tests cover exact messages, intended recipients, silent roster/level refreshes, duplicate/member attempts without a request, decline/join delivery, initial-state behavior, once-only notice IDs and sounds, the five-notice and 64-ID limits, animation timing, eviction/expiry, cancellation, UI teardown, root replacement, fallback UI, and preservation of authored templates/layouts/styles. Existing party and matchmaking integration tests remain passing.

Check the authored appearance in Studio with two clients. Verify Main is a TextLabel, Join/Error sounds exist under MainGUI.Sounds, and the Notifications area is high enough to show the intended stack. This checkout contains source scripts rather than the newly authored Roblox UI scene, so visual placement still needs that Studio check.
