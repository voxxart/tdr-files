# Batch 60: tower health caps and modifier results

Replace these existing scripts:

- `ServerScriptService.Main.TowerServer` — **ModuleScript**
- `ServerScriptService.Datastore` — **Script**

Add:

- `ServerScriptService.Simulation.ModifierRewards` — **ModuleScript**

Passive tower regeneration now clamps to MaxHealth after rounding. Medic healing already clamps to its target maximum. Intentional base overheal is unchanged.

Saved data gains `Losses` (number) and `ModifierWins` (table keyed by modifier name), initialized for old profiles without altering existing wins. A qualifying victory increments each enabled modifier's counter separately, along with the normal win/mode-win counters. Any enabled modifier with a negative reward bonus disqualifies all win and medal/completion credit, even if other modifiers raise the net multiplier above one. Actual GAME OVER outcomes increment Losses; a disqualified victory or a mid-match exit is not recorded as a defeat.

Coins, XP, gems and the existing Pumpkins/BattlePass payout are scaled once by the modifier policy for every match-end reward bracket, including early losses. Totals cannot go negative. Gamepass, first-medal and EXP-weekend bonuses still apply afterwards. Drop currencies and in-match cash are independent of this match-end reward policy. Each loaded player receives match-result credit at most once per match generation, rather than being eligible again after five seconds.

Modifier reward bonuses are centralized in `ModifierRewards.Bonuses`. Existing modifier values are retained.

Noobicus animation/queue changes are pending the user's example script; this batch does not alter the boss yet.
