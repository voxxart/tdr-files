# Batch 122 — Apply frost animation changes on replication

Game place only. Update both scripts together:

| Studio location | Script |
| --- | --- |
| ReplicatedStorage → GameModules | EnemyAnimationBudget |
| StarterPlayer → StarterPlayerScripts | Animations |

## Change

The reported live issue remains despite a visibility-check budget of 1024 and no client errors: walking does not slow or pause until timescale changes. Earlier regressions explicitly stepped the visibility budget, so they did not test frost updates independently of that path.

The animation state's existing TowerLevel attribute connection now listens for attribute changes and handles Frozen and FreezeRatio for enemy models as well. These changes immediately run the same cached-track speed updater used by the working timescale callback. Partial frost adjusts Walk/Walk2; entering/leaving full freeze adjusts all playing cached tracks. Playback is not restarted or sought.

EnemyAnimationBudget.RefreshFrost synchronizes freeze/manual-pause state and locomotion clocks without doing visibility checks or starting tracks. It runs before direct speed updates so thaw cannot retain a stale frozen pause. Deliberate ability pauses remain in effect. Direct speed updates also work if an enemy temporarily has no visibility-budget registration.

The shared visibility budget continues its existing reconciliation and offscreen animation work. Attribute connections are disconnected on state replacement, removal and destruction. TowerLevel upgrade handling is retained. No new per-enemy connection, polling loop, timer, remote, animation asset or server gameplay change is added.

## Optional Studio diagnostic

During a client test, select the affected model under Workspace.Mobs and add a Boolean attribute named DebugFrostAnimations set to true. On subsequent frost changes, client Output prints a line tagged [FrostAnimations122] with the model name, Frozen, FreezeRatio, timescale, registration status and the names/speeds returned by its actual Animator.GetPlayingAnimationTracks(). Frozen transitions are logged immediately; other frost updates are limited to one per second for that model.

Set the attribute to false or remove it to stop logging. No diagnostics run during normal play. If the issue persists, this output can show whether the live client receives frost changes and which actual track still moves.

## Verification

The lifecycle regression first failed against the previous runtime when a replicated partial freeze was required to update speed without a budget step or timescale change. It now covers direct partial/full freeze at 1×/1.5×/2×, pose/play-count preservation, thaw, manual pause preservation, missing registration, opt-in diagnostics, controller/folder replacement, hidden tracks, retry recovery, listener cleanup, tower exclusion and tower upgrades.

All 141 test files pass, including the existing frost, offscreen phase and visibility tests. Both runtime scripts compile, and whitespace checks pass. Live Studio behavior with the affected rigs still needs verification; the automated tests use mocked engine boundaries.

Older unpublished loading/admission changes are outside this batch.
