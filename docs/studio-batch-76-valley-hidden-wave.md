# Batch 76: Valley hidden wave

**Game place only. No Lobby changes.**

## Studio script list

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.HiddenWaveRules | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/HiddenWaveRules.luau |
| Add | ReplicatedStorage.GameModules.ModifierRewardPolicy | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/ModifierRewardPolicy.luau |
| Add | ServerScriptService.Simulation.HiddenWaveService | ModuleScript | Tower Defense R/ServerScriptService/Simulation/HiddenWaveService.luau |
| Add | StarterGui.GameGui.HiddenWave | LocalScript | Tower Defense R/StarterGui/GameGui/HiddenWave.client.luau |
| Update | ServerScriptService.Main.Round | ModuleScript | Tower Defense R/ServerScriptService/Main/Round.luau |
| Update | ServerScriptService.EnemySystem.EnemyService | ModuleScript | Tower Defense R/ServerScriptService/EnemySystem/EnemyService.luau |
| Update | ServerScriptService.Simulation.WaveService | ModuleScript | Tower Defense R/ServerScriptService/Simulation/WaveService.luau |
| Update | ServerScriptService.Simulation.ModifierRewards | ModuleScript | Tower Defense R/ServerScriptService/Simulation/ModifierRewards.luau |
| Update | ServerScriptService.Modifiers.Handler | Script | Tower Defense R/ServerScriptService/Modifiers/Handler.server.luau |
| Update | ServerScriptService.Datastore | Script | Tower Defense R/ServerScriptService/Datastore.server.luau |
| Update | ServerScriptService.BossSetups | Script | Tower Defense R/ServerScriptService/BossSetups.server.luau |
| Update | StarterGui.GameGui.GameController | LocalScript | Tower Defense R/StarterGui/GameGui/GameController.client.luau |

Install the additions and updates together. ModifierRewards now forwards to the shared ModifierRewardPolicy module, so the server and secret-wave endscreen use the same modifier calculation. Existing policy values and win/loss eligibility rules are retained.

## Required Studio assets

- The map must be named exactly **Valley** in ServerStorage.Maps. Its existing map assets/paths/base remain required.
- Put a Part/MeshPart or Model named **HiddenWaveStatue** anywhere inside that map, containing a **ProximityPrompt** under a valid part, attachment or model. The script disables it when the map is cloned, and opens it only during the wave-32 window. Its MaxActivationDistance is also checked on the server.
- The map's BasePart named **Grass** fades to RGB **56, 23, 23** when wave 33 starts. All BaseParts with that name are supported.
- **ReplicatedStorage.Mobs.DOOM MK.X** must be a working enemy Model using the existing enemy-template structure, including EnemyStats.Health, MaxHealth, Speed and HipHeight, and a root BasePart. A missing/incomplete template leaves the statue prompt closed and warns in server Output instead of charging for an empty secret wave.
- The existing **ReplicatedStorage.Particle.DeathWishLighting** template is reused. No new lighting instances or wave-counter UI need to be authored manually.

The server creates **ReplicatedStorage.Events.HiddenWave** as a RemoteEvent if absent. There is no client-callable unlock or cash-grant endpoint.

## Unlock and transition

At the start of **Hard wave 32 on Valley**, the statue prompt opens for **40 game seconds**, following simulation speed and pause. One nearby living player can purchase it for **$100,000 in-match Cash**. Insufficient funds show an error. Payment is atomic, can happen only once, disables the prompt, and fades the statue's BaseParts to RGB **255, 0, 0** over two real seconds. Buying the statue arms the unlock; it does not summon an enemy immediately.

When wave 32 is fully cleared, including all scheduled spawns, the server checks:

1. Mode is Hard and map is exactly Valley.
2. Last Life is enabled.
3. The statue was purchased within its window.
4. Swordmaster was actually killed during wave 32 on this map. Reaching the base or external removal does not count.
5. The existing TotalGameTime counter is strictly below **16:00**, using real elapsed game time rather than accelerated simulation time.

If any requirement fails, normal wave-32 triumph proceeds. If all pass, the match continues directly to **wave 33** without awarding a wave-32 triumph or its badges. The special cash pool replaces the ordinary wave-32 intermission bonus. One **$1,500,000 total Cash pool** is split among the current players with valid Cash values:

| Players | Cash per player |
|---|---:|
| Solo | $1,500,000 |
| 2 | $750,000 |
| 3 | $500,000 |
| 4 | $375,000 |

Wave 33 currently spawns **one DOOM MK.X**, with a one-game-second spawn delay. This specific spawn bypasses enemy-count multipliers. The wave timer starts at **100:00**, overriding a general WaveDurationSeconds setting. It follows the existing final-wave rules: skipping and timer expiry cannot award victory while enemies/spawn work remain. DOOM MK.X must actually be defeated; an escaped or externally removed secret boss does not produce a victory.

## Presentation and rewards

Starting wave 33 sends the client event, scrambles/shakes/tints GameGui.Info.Wave.Count at up to 10 updates per second, fades Grass over two seconds, and applies Death Wish lighting. The lighting does not enable Death Wish's modifier flag, extra starting cash, economy, combat penalties, or ambience. Swordmaster's theme is not restarted for the new wave; no new secret-wave track was requested. DOOM MK.X receives the normal IsBoss marker for existing boss-aware systems.

Winning wave 33 awards hidden-wave badge **1983420229696714**, the normal Hard victory outcome, and an **additional 400 Coins + 200 Gems per player**. These flat extras come after the existing base/medal reward calculation; a combined reward multiplier below 1 still reduces them. Existing reducing modifiers continue to prevent win/medal credit under the normal policy. The existing once-per-match save guard prevents duplicate payouts.

Defeat or a mid-match exit during the secret wave calculates rewards/highest-wave progress as **wave 32** and grants no hidden bonus or badge. The secret-wave endscreen uses the same reward policy, rounding, XP pass and first-medal ordering as the server. The actual wave remains 33 during play.

## Cleanup and verification

The unlock uses one match-owned prompt connection and scheduled deadline, with server checks for current match/wave, distance, health, funds, pause and repeat requests. Enemy kills use the existing death pipeline rather than additional per-enemy listeners. Cash is granted once without per-frame work or additional datastore writes. Map color tweens are finite and restored/cancelled when another match begins. Lighting clones are owned and removed on reset. The glitch uses one throttled client worker, restores its label, and disconnects at wave/match end or Script destruction; late clients also read replicated state.

Automated checks execute the actual round/wave controller, unlock service, enemy spawn count override, client counter, lighting fragment, datastore payout and endscreen math. They cover eligibility/time boundaries, prompt distance/funds/expiry/duplicate purchases, real boss kills, delayed spawns, all group sizes, pause, success badge, defeat, stale callbacks/restarts, reward reductions, medals, XP and once-only payouts. Inspect the two fades, lighting and glitch in Roblox Studio with the authored map/enemy assets.
