# Batch 74: Game nametag effects

**Game place only. No Lobby scripts change in this batch.**

## Studio list

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.Nametag | Script | Tower Defense R/ServerScriptService/Nametag.server.luau |
| Add | ReplicatedStorage.GameModules.Nametags | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/Nametags.luau |
| Add | ReplicatedStorage.GameModules.NametagEffects | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/NametagEffects.luau |
| Add | StarterPlayer.StarterPlayerScripts.NametagEffects | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/NametagEffects.client.luau |

If any listed addition already exists in Studio, update that instance rather than creating a duplicate. Replace the existing Nametag Script with this source; the temporary companion server script discussed earlier is not used. Existing TitleTemplate, Crown, EasyVisuals, OwnerFlairs and Events.Nametag assets remain in use.

## Current appearance

The game Nametags module copies the latest Lobby definitions exactly: **HiddenWave** has the configured glitch effect; **Sunset** has its Wave field commented out and **Developer** has no Effect field. These choices are preserved rather than restoring the earlier trial defaults. Both wave and glitch renderers are available in the game. Enable or tune an Effect in each place's Nametags module when changing those choices later.

Your pasted game Nametag script is the baseline. Its fonts, gradients, rank styles, crown/particle handling and IsGhost behavior remain. The server marks existing display-name and visible rank labels for local rendering; it does not replicate animation frames. Ghosts retain the 0.65 name/stroke transparency, hidden level/rank, and crown/particle cleanup. Leaving ghost state restores rank visibility for the equipped rank style. Effects respect subsequent opacity/style changes.

## Game data and lifecycle

The Script reads the already-loaded `_G.DataStore` profile. It waits safely for initialization, supports string and legacy list forms of EquippedFlairs, handles existing players and future joins, and cancels old character work on respawn/removal. A flair equip request accepts only defined, already-owned flairs (or Default). It updates that loaded profile through the existing game data lifecycle, without using the match-reward SavePlayerData function for a cosmetic change.

The shared client renderer/discovery protocol retains its LobbyNametagEffect tag and LobbyNametagKey attribute names in both places. This is an internal protocol, not a dependency on the Lobby server or shop. One shared client animator, visibility/distance culling, bounded fragment pools and cached asynchronous font measurements provide the same performance behavior as the Lobby trial. Removed labels and scripts release their listeners and animation layers.

## Verification

Automated checks execute the actual game server Script with delayed profiles, ownership checks, legacy data, ghost transitions, respawns and cleanup. The existing renderer suite also runs against the game modules/bootstrap, including ghost opacity propagation, wave/glitch layers, font/gradient synchronization, distance culling and cleanup.

In Studio, join with an equipped HiddenWave nametag, view another player, toggle ghost state, respawn, and compare the appearance to the Lobby. For a wave trial, enable Sunset's commented Effect entry in the game Nametags module. Roblox Studio is needed to judge the final visual appearance.
