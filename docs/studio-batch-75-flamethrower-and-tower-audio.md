# Batch 75: Flamethrower targeting and tower audio

**Game place only. No Lobby changes.**

## Studio list

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.FlamethrowerPresentation | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/FlamethrowerPresentation.luau |
| Update | ReplicatedStorage.GameModules.SettingsAudio | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/SettingsAudio.luau |
| Update | ServerScriptService.Main.TowerServer | ModuleScript | Tower Defense R/ServerScriptService/Main/TowerServer.luau |
| Update | ServerScriptService.Simulation.TargetPolicy | ModuleScript | Tower Defense R/ServerScriptService/Simulation/TargetPolicy.luau |
| Update | ServerScriptService.TowerSystem.Targeting | ModuleScript | Tower Defense R/ServerScriptService/TowerSystem/Targeting.luau |
| Update | ServerScriptService.TowerSystem.PrimaryAttack | ModuleScript | Tower Defense R/ServerScriptService/TowerSystem/PrimaryAttack.luau |
| Update | StarterPlayer.StarterPlayerScripts.Animations | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Animations.client.luau |

## Flamethrower targeting

Towers with Config.Flamethrower prefer detectable enemies in range that are not already burning. Their selected First / Last / Near / Strong / Weak mode orders those unburned targets. After all detectable enemies are burning, the same mode chooses among the whole eligible group. A lone detectable enemy remains a target while burning. Forced Aggro retains its existing priority.

Burn state comes from both the active enemy runtime's BurnUntil game-time timestamp and a pending Effects.BurnTime request. The legacy request is cleared by the enemy simulation, so checking it alone would mistakenly treat active fires as unburned. Expired burns become eligible for the unburned preference again. This spreads ignition across enemies over successive attacks; it does not instantly ignite the entire range in one attack.

Flamethrowers turn toward their newly selected target before resolving their existing cone damage. Cone hits respect Hidden/Flying/Lead detection, and targeting skips invincible or undamageable lead enemies. Existing configured damage, cooldown, burn duration, burn damage, cone angle, and skin-specific burn particles remain in use. Other towers keep their ordinary targeting behavior.

## Flame sound cleanup

One shared client worker owns active flame bursts, instead of one delayed coroutine per firing tower. Repeated attacks refresh a 0.75 game-second burst. Replacing a sound or emitter during an upgrade first stops the old references. The worker also stops sound/emission on stun, tower death/removal, pause, match end, and client Script destruction. A missing emitter does not prevent sound cleanup. Active sounds follow changes to game speed, and the worker disconnects when no bursts remain.

The secondary attack sound lookup also now assigns and returns the ordinary HumanoidRootPart.Secondary Sound, fixing a missing assignment that could leave those attacks silent.

## Tower audibility

SettingsAudio still applies authored Sound.Volume, authored SoundGroup volume/effects, and the independent Towers/Music/Ambience sliders. It changes spatial falloff for part/attachment sounds under Workspace.Towers, Units, and Visual to Linear with a full-volume radius of 50 studs and a maximum distance of 350 studs. This keeps nearby towers audible from the elevated gameplay camera. Enemy-specific spatial ranges and music/ambience settings remain authored.

A single CompressorSoundEffect on the Towers scene group controls louder overlapping combat sounds: threshold -12 dB, ratio 4:1, attack 0.1 seconds, release 0.2 seconds, zero makeup gain. It does not change the slider's 0–100% range. Reparenting sounds out of the tower category or destroying the settings controller restores their original spatial settings and routing.

## Verification

Automated checks execute the real targeting, primary attack, cone hit logic, flame presentation module/wrapper, and SettingsAudio. They cover burn spreading in every target mode, all-burning and lone-target fallback, pending/active/expired burns, detection/aggro, upgrade interruptions, stun/death/sale/pause/end cleanup, game speed changes, slider mute/full volume, authored mix preservation, cloned/late sounds, and routing restoration.

In Studio, listen to one or two towers from the normal gameplay camera and compare with a crowded battlefield. Test flamethrower upgrades during continuous fire, enemy removal, stun and selling. Automated checks verify state/routing behavior; the final perceived loudness depends on the Roblox camera and sound assets.
