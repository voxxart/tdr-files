# Batch 124 — Ability hotbar, per-tower cooldowns and Mob Farm totals

Game place only. Install all eight runtime sources together; four are new ModuleScripts.

| Action | Studio location | Type | Source |
| --- | --- | --- | --- |
| Add | ReplicatedStorage → GameModules → TowerAbilities | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/TowerAbilities.luau |
| Add | ReplicatedStorage → GameModules → AbilityRoster | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/AbilityRoster.luau |
| Add | ReplicatedStorage → GameModules → AbilityHotbar | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/AbilityHotbar.luau |
| Add | ServerScriptService → TowerSystem → AbilityCooldowns | ModuleScript | Tower Defense R/ServerScriptService/TowerSystem/AbilityCooldowns.luau |
| Update | ServerScriptService → Main → TowerServer | ModuleScript | Tower Defense R/ServerScriptService/Main/TowerServer.luau |
| Update | ServerScriptService → TowerSystem → SupportService | ModuleScript | Tower Defense R/ServerScriptService/TowerSystem/SupportService.luau |
| Update | ServerScriptService → TowerSystem → Supports → Farm | ModuleScript | Tower Defense R/ServerScriptService/TowerSystem/Supports/Farm.luau |
| Update | StarterGui → GameGui → GameController | LocalScript | Tower Defense R/StarterGui/GameGui/GameController.client.luau |

## UI paths

Use the authored buttons; no ability buttons are cloned:

- GameGui.AbilityHotbar.CTA
- GameGui.AbilityHotbar.Cavalry
- GameGui.AbilityHotbar.Gunslinger
- GameGui.AbilityHotbar.SergeantRage
- GameGui.AbilityHotbar.HelicopterAbilities.Follow
- GameGui.AbilityHotbar.HelicopterAbilities.Pursuit

Each is a GuiButton with Amount and Keybind TextLabels, Cooldown.Count, and the existing Locked/Disabled overlays. An existing ACooldown value is updated for compatibility. Existing icon/interactions assets remain in use.

Upgrade buttons stay under GameGui.UpgradeUI.TowerStats.Abilities and use the new Keybind label. Mob Farm's total uses GameGui.UpgradeUI.ExtraButtons.ExtraStats.TotalCash.Count, alongside TotalDamage.Count.

## Controls and grouping

Unlocked ability types receive F, G, C, V, B, M, L in acquisition order. The current six types exclude Reaper. In-place upgrades can add a type. Multiple towers share one button; Amount is the number ready to cast. Selling/destroying the last tower of a type removes its group and shifts later bindings up. Selling one of several retains the binding. A bounded list of type names preserves ordering across a HUD reset within this client session; it is not saved to a datastore.

Clicking/tapping or releasing an assigned key activates the nearest ready owned tower of that type. Holding a button/key previews that tower with one reusable local highlight. Stunned, disabled, corrupted, dead, unowned and cooling-down towers cannot be selected for a cast. Cavalry still requires its configured cash cost.

The hotbar slides/scales away when the upgrade panel opens and becomes non-interactive immediately. The matching key and cooldown appear on the upgrade button; the key targets the selected tower while that panel is open, rather than consuming another tower's cast. Placement, bounty aiming and match completion also suppress hotbar input. Text input, processed keyboard events, focus loss and interrupted holds cannot trigger a cast later.

When no tower in a group is ready, Cooldown shows the smallest remaining cooldown. Otherwise it stays hidden. HelicopterAbilities appears when a mode is available, then reveals Follow/Pursuit as they unlock. Follow and Pursuit retain their shared cooldown on an individual helicopter; other helicopters remain usable.

Gunslinger starts the existing bounty aiming flow from the chosen Outlaw, including range clamping and Q cancellation. Invalid targets consume no cooldown. Opening the upgrade panel while aiming from the hotbar cancels that aim. Reaper remains upgrade-only, with its existing ONE/MAX, hard/soft cooldown and hold rules unchanged.

## Server state

The client-wide GlobalCooldowns table and its countdown workers are removed for the six hotbar types. Each cast now reserves its tower synchronously on the server, before any yielding work. Existing ownership/live-match/stun/corruption checks remain, and disabled/unlocked ability checks are enforced server-side. Repeated requests cannot bypass a cast's cooldown, including immediately after an upgrade rewrites CanBuff.

Cooldowns use BuffCooldown with the existing Death Wish ability multiplier, never ending before BuffLegnth. They follow the shared match clock through pauses and speed changes. Remaining game seconds replicate as AbilityCooldownRemaining on the tower, at most ten updates per real second while a timer is active. Both UIs consume that state. Active effect duration and the final wait use the same deadline. Failed Cavalry spawns refund their cash, clear the reservation, and do not count as successful ability uses.

A brief client pending reservation prevents rapid taps selecting the same tower before server state arrives. If no server cooldown arrives, it expires after one real second. This is presentation/input bookkeeping; it cannot authorize a cast or change server cooldowns.

SupportService accepts a new cast after its previous one-shot scope has completed, without waiting for the next cleanup sweep. Removed towers, cancelled scopes and ended/replaced match generations release timer state. No new remote or datastore field is required.

## Mob Farm totals

Config.TotalCash accumulates actual cash paid after rounding, Generous Farms and economy debuffs. It survives in-place upgrades and is copied by the existing replacement-upgrade compatibility path. Towers with Config.Cash show TotalCash and hide TotalDamage; other towers retain their damage total. CashReward towers such as Outlaw retain their current damage display.

## Performance and verification

One dirty-driven client heartbeat updates the hotbar at 10 Hz, with event-based membership/state tracking and value listeners restricted to relevant owned-tower values. Nearest-tower checks inspect only the requested local ability group. There are no button clones, per-tower UI countdown loops or additional per-frame workspace scans. One reusable highlight and bounded UI tweens provide the effects. The server adds its active cooldown pass to the existing combat heartbeat, capped at 10 Hz.

All 144 top-level test files pass. Coverage executes the hotbar/roster, actual server CTA/Sergeant/Cavalry/Helicopter handlers, bounty aiming/acceptance, Farm payout/UI logic and support ownership. It covers grouping/key compaction, nearest ready ownership, rapid requests, earliest cooldown, shared upgrade bindings, input focus/priority/cancellation, helicopter unlocks, HUD reset ordering, server replay and upgrade resistance, costs/refunds, duration restoration, match-clock pause/speed behavior, stale cancellation and cleanup. All eight runtime sources compile and whitespace checks pass.

The UI tests use mocked Roblox boundaries. In Studio, verify the authored layout/tween appearance, mouse/touch/key holds, several towers of the same type, upgrades, selling, switching timescale, helicopter modes, bounty placement and a respawn.

Older unpublished loading/admission changes are outside this batch, including the separate pending GameController loading edits.
