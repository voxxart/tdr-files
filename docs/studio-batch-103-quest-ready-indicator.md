# Batch 103: Quest and achievement claim-ready indicator

**Lobby feature. The shared QuestEngine helper is synchronized in both places; no game UI or game reward behavior changes.**

| Place | Action | Studio path | Object type | Repository source |
|---|---|---|---|---|
| Lobby | Update | StarterGui.MainGUI.QuestMenu | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/QuestMenu.client.luau |
| Lobby | Update | ServerScriptService.QuestSystem.Service | ModuleScript | Tower Defense R (Lobby)/ServerScriptService/QuestSystem/Service.luau |
| Lobby | Update | ReplicatedStorage.GameModules.QuestEngine | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/QuestEngine.luau |
| Game | Sync shared copy | ReplicatedStorage.GameModules.QuestEngine | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/QuestEngine.luau |

Install the three Lobby scripts together. The Game copy has the same new helper for source consistency, but does not start an indicator or a new update worker.

## Indicator behavior

The indicator is the existing **MainGUI.Buttons.Quests.Indicator** GuiObject, as confirmed by the user. It becomes visible and gently pulses when any daily quest, weekly quest or achievement is ready and unclaimed. Already claimed entries do not trigger it. A claim waiting for its save retry remains claimable, so the indicator remains active until confirmation.

The indicator works before the quest menu has ever opened and continues working while it is closed. It hides and stops pulsing once nothing remains claimable. Claim responses update it immediately; newly loaded data, playtime/progress changes and quest rollovers are checked by the existing five-second server worker.

The pulse uses one repeating, reversing Sine/InOut tween: 0.75 seconds per leg, between the authored UIScale baseline and 112% of that scale. It scales only Indicator. An existing UIScale is reused; if missing, one is created on the indicator. Repeated ready updates do not restart the tween. Hiding the ScreenGui, Buttons container or Quests button stops the tween and restores the original scale; showing them resumes it if still ready. Script teardown cancels/destroys its tween and removes only a UIScale it created. Missing indicators safely leave the existing quest menu functional.

## Updates and performance

QuestEngine.HasClaimable uses the canonical ledger, progress baselines and claim flags. It returns as soon as it finds something ready, avoiding allocation and sorting of full reward rows for a closed menu. The synchronized helper preserves the existing daily/weekly assignment and achievement migration behavior.

The existing QuestRequest and QuestState remotes are reused. Watch registers passive readiness updates; Snapshot requests full card state while open; Close stops full card updates but keeps the indicator subscription; Unwatch removes the subscription on UI destruction. Passive registration has its own work throttle so rapid unsubscribe/re-subscribe requests cannot force repeated scans, and does not consume the claim rate limit.

There is still one existing five-second server worker. Open menus receive their normal snapshots. Closed menus receive only a Ready boolean when that value changes. No additional polling loop, per-player worker, per-card request, new remote or datastore write is added. Hidden menus do not create/rebuild cards for readiness-only messages. Player removal clears subscription bookkeeping.

## Validation

All **128 top-level test files pass**. The new execution test runs the actual engine, service and quest UI, covering readiness agreement across daily/weekly/achievements, claim flags and rollover, delayed data loading, closed-menu summaries without card snapshots, no unchanged notifications/tween restarts, pending save retries, last-claim clearing, hidden-parent pause/resume, scale preservation, owned-scale cleanup, subscription cleanup, rate-limit compatibility and subscription-churn throttling. Existing quest, crate, weekly reward and broader integration tests pass as well.

All four runtime files compile and whitespace checks pass. Confirm the authored indicator's appearance in Studio.
