# Batch 99: Keep Swordmaster walking during animationless regeneration

**Game place only. No Lobby changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ServerScriptService.EnemyAttacks.Bosses.Swordmaster | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Swordmaster.luau |
| Update | StarterPlayer.StarterPlayerScripts.Animations | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Animations.client.luau |

Previously, every Swordmaster cast stopped the client's cached Walk track. ShieldRegen correctly skipped a missing optional animation, but Walk had already stopped, leaving the default model pose until the cast finished.

The server now resolves the track before announcing the cast. For an optional cast that does not freeze movement and has no loaded track, it sends BlockWalk=false and sets SwordmasterAnimationActive=false. The client keeps the existing Walk track playing, including its current playback position, throughout regeneration. It does not restart Walk at the end of that cast.

When ShieldRegen has a usable animation, it still replaces Walk for the cast and Walk resumes afterward. Required/frozen abilities retain their existing animation lock. The separate gameplay cast flag and queue remain active throughout regeneration, so attacks cannot overlap. Shield restoration, particles, sounds, cooldowns, movement and damage values remain unchanged.

The replicated animation flag covers clients that see a boss before receiving its Start event. Cast IDs still prevent an old End event from unlocking a newer cast. The new metadata uses the existing SwordMaster.Ability event; no new remote, timer, Heartbeat or per-model connection is added. Install both scripts together; no settings or model asset changes are needed.

Validation: all 125 test files pass. Actual server tests remove the optional animation, verify shield restoration and non-blocking cast metadata, then restore the asset and verify that its track loads normally. Client tests execute the real cached-track stop helper and cast handler, checking uninterrupted Walk/time position, no restart after an animationless cast, optional-animation replacement, late observers and stale End events. Both updated scripts compile and whitespace checks pass. Confirm the authored model's pose in Studio.
