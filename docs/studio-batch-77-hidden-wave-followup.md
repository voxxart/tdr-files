# Batch 77: Hidden-wave transition, enemies, music and visuals

**Game place only.** Apply these updates after the batch-76 installation and the GameController UI restoration.

| Studio path | Object type | Repository source |
|---|---|---|
| ServerScriptService.Main.Round | ModuleScript | Tower Defense R/ServerScriptService/Main/Round.luau |
| ServerScriptService.Simulation.HiddenWaveService | ModuleScript | Tower Defense R/ServerScriptService/Simulation/HiddenWaveService.luau |
| ReplicatedStorage.GameModules.BossMusicConfig | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/BossMusicConfig.luau |
| ServerScriptService.BossSetups | Script | Tower Defense R/ServerScriptService/BossSetups.server.luau |
| StarterGui.GameGui.HiddenWave | LocalScript | Tower Defense R/StarterGui/GameGui/HiddenWave.client.luau |

Add a **Sound** named **HiddenWave** directly under **Workspace.Music**, with its SoundId and authored Volume set to the desired track. The existing boss audio mixer owns playback, looping and fades, and the Music slider controls its volume.

## Changes

- An eligible wave-32 clear now runs the normal five-game-second countdown before setting Wave to 33 and spawning enemies. Pause freezes the countdown; an instant-wave request does not bypass it. Eligibility and the entry cash pool are resolved when wave 32 clears, before this countdown. A cancelled old countdown cannot continue into a replacement match.
- Grass fades to RGB 56, 23, 23 over **three real seconds** during the transition. The statue's red fade remains two seconds.
- Wave 33 starts **Workspace.Music.HiddenWave** through the existing boss-music system. It does not replay Swordmaster's track or restart when DOOM MK.X appears. It follows the existing final-boss music lifecycle and fades out on boss defeat or match end.
- Wave 33 reuses the actual Hard wave-28 spawn definition, preserving its enemy counts, delays, health and speed multipliers, then adds one DOOM MK.X. Future changes to Hard wave 28 are inherited automatically. DOOM MK.X's count still bypasses enemy-count multipliers, and victory still requires all escorts/spawn work to clear as well as the boss being defeated.
- The wave-counter glitch now alternates its red with **purple RGB 170, 0, 255** instead of cyan.

## Verification

Existing tests execute the actual round and wave definitions to check the five-second transition, pause, instant-wave requests and restart cancellation; all eight wave-28 groups plus the extra boss; no victory while escorts remain; three-second grass/two-second statue tweens; HiddenWave music selection, slider gain, one playback and boss-death fade; and purple glitch flashes with label cleanup. Judge the final fade and music balance in Roblox Studio.
