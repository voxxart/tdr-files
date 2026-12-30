# Batch 110: Enable valid party invite buttons

Update **Lobby → ReplicatedStorage.GameModules.PartyMenuUI** (ModuleScript) from `Tower Defense R (Lobby)/ReplicatedStorage/GameModules/PartyMenuUI.luau`.

Eligible player-row Invite buttons now set Interactable along with Active and AutoButtonColor. Previously a button cloned from a template with Interactable disabled remained physically unclickable even when the party renderer enabled Active. Pending invites, existing members, nonleaders and full parties still disable both properties. Server permissions, request throttling and invitation validation remain unchanged.

The actual UI execution check now starts with an inactive, non-interactable player-button template. It reproduces the original failure before the fix and passes afterward, including invite/accept/decline, disabled/busy click sounds and cleanup. PartyMenuUI compiles and whitespace checks pass. An additional local execution of the real server party service with Studio-style UserIds -1 and -2 successfully sent and accepted an invitation.

Party invites can be tested using Studio Servers & Clients. Actual teleports require a published-server test. This fixes a reproduced template-state problem; the user's specific Studio cause still depends on the authored hierarchy and Output. Exact required paths are listed in Batch 108.
