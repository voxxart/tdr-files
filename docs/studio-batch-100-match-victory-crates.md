# Batch 100: Crate drops from match victories

**Game place only. No Lobby changes.** Uses the existing shared crate catalog/profile receipt system from the crate inventory and weekly quest batches.

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ServerScriptService.Simulation.MatchCrateRewards | ModuleScript | Tower Defense R/ServerScriptService/Simulation/MatchCrateRewards.luau |
| Add | StarterGui.GameGui.MatchCrateRewards | LocalScript | Tower Defense R/StarterGui/GameGui/MatchCrateRewards.client.luau |
| Update | ServerScriptService.Datastore | Script | Tower Defense R/ServerScriptService/Datastore.server.luau |

Install all three together. GameController, Lobby scripts, CrateProfile and CrateDefinitions do not need source changes for this batch.

## Drop rules

| Result/mode | Independent chance per eligible crate, per player |
|---|---:|
| Easy victory | 1% |
| Normal victory | 3% |
| Hard victory | 5% |
| Any loss | 0% |
| Other modes | 0% until explicitly configured |

At server-declared VICTORY, each participating player gets a separate roll for each crate whose definition has OnSale=true and a nonempty Rewards pool. The rolls are independent: Hallow alone, Lovely alone, both or neither are all possible when both are enabled. Each success grants exactly one of that type **per match**, and winning another match can add another crate of that type to inventory. Existing stock and owned skins do not change the odds.

The current repository catalog enables Hallow and disables Deluxe. A future Lovely definition (or any other valid crate) automatically joins the drop pool when OnSale=true; no per-crate entry is needed in the reward module. ProductId is not required for an earned drop. Later sale changes do not cancel a drop already selected for a completed match.

Odds are fixed in the server module. Gamepasses, VIP/luck fields, first completion, map difficulty, matchmaking multipliers, modifiers, hidden-wave bonuses and EXP events do not boost or reduce them. A server VICTORY remains the trigger even if a reducing modifier disqualifies the normal win statistic/medal. There is one drop evaluation at the final victory, not a roll per wave or per enemy.

## Saves and duplicate protection

The server observes the authoritative match result and snapshots its participant roster. No client request rolls, selects or grants a crate. Return-button spam, repeated result signals and players joining after the result cannot reroll the completed match. Startup has one live reward owner.

Successful selections are captured once before any yielding/save work. UpdateAsync retries use the same selection. A server-session GUID plus match generation identifies the receipt; the player's profile key supplies account isolation. Receipt Kind=Match and the Match: prefix reuse the existing earned-crate receipt merge path in QuestCrateReceipts. They do not claim or modify a quest.

Only successful drops require a datastore write. All types won by a player are committed together to their latest canonical profile as Earned stock, with Paid stock preserved. No-drop results and losses do not issue drop writes. The update transform has no random roll, external effect or yield. Existing receipts prevent duplicate credits even if a save commits but its acknowledgement is lost.

The update starts from current stored data so it preserves concurrent balances, paid purchases, stock and quest receipts. Existing CrateProfile synchronization protects the grant from stale game/Lobby saves and prevents a consumed crate being restored by an old snapshot. Earned drops use the existing earned-crate opening rules, including for players restricted from Robux crate purchases.

Failed saves retry without rerolling. Pending promises retain a profile snapshot for disconnects, and shutdown flushes them within the existing overall 25-second save deadline. Delayed profile loading is supported. A pending previous-match grant can finish saving after a new match begins without appearing on that new match's endscreen. As with other datastore rewards, a persistent Roblox datastore outage can leave a save unconfirmed; the UI does not advertise an unconfirmed crate.

## Endscreen frames

Use existing frames at:

```text
GameGui.EndScreen.Rewards.Rewards.Hallow
GameGui.EndScreen.Rewards.Rewards.Lovely
```

Replace Hallow/Lovely with each catalog key. DisplayName is accepted as a fallback frame name. The script only sets these frames' Visible property; it does not clone frames or change text, icons, size, sound, animation or the containing endscreen's visibility. Missing frames are safely ignored.

Frames become visible only after the server confirms the grant's save and while the current outcome is VICTORY. Non-awarded types, losses and stale previous-match results remain hidden. Results received before/after the endscreen opens both work. The script handles frames that replicate later and disconnects its four event listeners on destruction. There is no UI polling, per-frame loop or client grant endpoint.

The server publishes MatchCrateRewardMatchId on Info and a saved MatchCrateRewardResult JSON snapshot on the winning player. Both are presentation data; client edits cannot change inventory.

## Validation

**All 127 top-level test files pass.** New tests execute the actual reward service, shared profile merge and endscreen client. They cover all independent outcomes, exact 1/3/5 percent boundaries, sale/ownership rules, separate party rolls, one of a type per win, repeated wins, no losses/unsupported modes/boosts, terminal replay, late joins/loading, callback retry, save acknowledgement loss, concurrent balances/paid stock, stale/consumed inventory, disconnect/shutdown and match replacement. UI tests cover saved/current victories, individual frames, late frames/observers, malformed/stale results, unchanged other UI and cleanup. Existing currency/datastore integration tests run with the new service too.

All three runtime scripts compile and whitespace checks pass. Verify the authored crate frame names in Studio; no live Roblox playtest was available in the workspace.
