# Batch 86: Doombringer red lightning and rage missile sequence

**Game place only.** Add both new modules first, then update the four existing scripts/modules below.

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Add | ReplicatedStorage.GameModules.DoombringerMissilePath | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/DoombringerMissilePath.luau |
| Add | ReplicatedStorage.GameModules.DoombringerMissileVisuals | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/DoombringerMissileVisuals.luau |
| Update | ReplicatedStorage.GameModules.DoombringerSettings | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/DoombringerSettings.luau |
| Update | ServerScriptService.EnemyAttacks.Bosses.Doombringer | ModuleScript | Tower Defense R/ServerScriptService/EnemyAttacks/Bosses/Doombringer.luau |
| Update | StarterPlayer.StarterPlayerScripts.MinibossAbilities.Doombringer | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/MinibossAbilities/Doombringer.client.luau |
| Update | StarterPlayer.StarterPlayerScripts.Towers.Reaper | LocalScript | Tower Defense R/StarterPlayer/StarterPlayerScripts/Towers/Reaper.client.luau |

No changes to the registration Script, global Animations LocalScript, EnemyRenderer, tower stun modules, Summon Script, or Lobby scripts are needed for this batch. Keep their previously published versions installed. The existing DoombringerEvents.Ability event carries the missile presentation messages; there are no new remotes or client damage endpoints.

## Required assets

- **Doombringer.Missiles.Cannon.Start** — Attachment, or a BasePart. Its world transform is the launch point. This hierarchy belongs inside the Doombringer enemy template.
- **Doombringer.HumanoidRootPart.Rocket** — Sound used for each launch.
- **ReplicatedStorage.Particles.Rocket** — BasePart or Model used for the missile visual. The older singular Particle.Rocket location is supported as a fallback.
- **Workspace.Visual** — existing cosmetic container.

Rocket models can contain multiple parts, authored Trails and ParticleEmitters. The renderer preserves their relative offsets, enables their emitters and removes cloned Scripts/LocalScripts. It makes the cosmetic parts anchored, noncolliding, nontouching and nonqueryable. If there is no Trail, it supplies a glowing yellow-to-red exhaust trail. Existing template **FrontOffset** CFrame attributes are honored to correct an asset whose authored nose does not point along local -Z; otherwise local -Z is the default nose direction.

The client samples the visible cannon transform for an exact launch from the interpolated rig, with the server launch position as fallback. Missing rocket visuals cannot change server damage. A missing server Cannon.Start logs a warning and skips the missile burst while still allowing the queued Summon follow-up.

## Rage sequence

Rage still triggers once at **30% max health** through the existing priority queue. The existing Scream animation lasts **1.88 game seconds**, with the boss stationary during the clip. Existing smite selection and the 1.3x original-speed increase remain.

At **0.42 seconds**:

1. The existing rage smites impact with red lightning.
2. All surviving valid towers receive a **5-second scream stun**, including flying/cliff towers. Existing Tree shields and tower stun hooks handle protection normally.
3. An **8-missile burst** begins. Each missile launches from Cannon.Start and restarts the Rocket sound, with **0.08 game seconds between launches**. The eighth launch is at 0.98 seconds, inside the Scream clip.

Each missile chooses a random valid tower's position at launch; repeats are allowed. Its flight lasts **3–4 game seconds**, with individually varied height, side offset, curl phase and turns. If no valid tower remains, the burst uses the stored smite locations or the boss's ground position. Target positions are locked for visual/server agreement; the explosion affects whatever valid towers are actually there when it arrives, including newly placed towers.

At each authoritative impact, towers whose PrimaryPart is within **5 studs in 3D** receive **80 flat damage**. Survivors receive a **3-second stun**. Multiple missile blasts can damage the same tower. They use the existing tower-owned stun lifetime, so duplicate stuns expire correctly and caster death cannot strand an already applied stun. Tree damage shields and stun protection retain their existing behavior.

**Summon is the next ability after the burst**, ahead of regular abilities that were already waiting. If Summon was already queued, that entry is promoted rather than duplicated. Its normal cooldown restarts after the forced cast completes. The existing four-second recovery gap remains, and the queue also waits until the last missile's planned impact if settings make a flight longer than that gap. The boss resumes walking after the Scream clip; the following ability waits for the sequence barrier. Health rewards and other attacks are unchanged.

The new RageStunDuration and Missiles table in **DoombringerSettings** control damage, radius, stun, count, launch spacing, flight time, height and curl.

## Red lightning

Only Doombringer's smite action supplies the red tint. Bolt, branches, impact orb and impact light all use **255, 0, 0**. Reaper's normal blue lightning and target warnings keep their previous colors. Color is passed through the asynchronous effect helpers per strike; shared defaults are not mutated. The setting is CONFIG.DoombringerColor in the Reaper LocalScript.

## Motion, performance and cleanup

The missile path uses a skyward cubic curve with a smooth curl that fades out at both endpoints. A 64-sample distance lookup keeps travel even. The model faces the actual curve tangent, and the right axis is transported continuously through the ascent/turn/dive to avoid the vertical-up singularity and sudden roll flips. Position never relies on a physics rocket or an invisible aim part.

All cosmetic missiles share the existing Doombringer FX heartbeat and one BulkMoveTo batch per update. Each frame uses cached model-part offsets and reusable arrays. The visual manager caps active/retiring missiles at 64 and explosion pulses at 32. Trails briefly fade after impact; explosions expand/fade locally. There are no per-missile render connections or server physics parts, and the heartbeat disconnects once cast effects, missiles and fades are all idle.

Server impacts belong to BossScope and the match game clock. Pause and timescale changes affect both server arrival and visual progress. Cancelling/killing the caster cancels future impacts and clears that boss's client missiles, including a burst that outlived the Scream animation. Committed tower stuns remain independently owned. Source removal, match end and script destruction also clear the cosmetic work.

## Verification

All **115 test files pass**. New path/visual integration checks execute the production modules and verify endpoints, analytic tangents, ascent/dive direction, curve continuity, even travel, every-frame nose alignment, roll stability, visible-cannon launch, Parts/Models, authored front-axis correction, trails, batching, pause, impacts, capacity and teardown. Actual lightning helpers are tested with simultaneous red and blue strikes to verify color isolation through delayed impacts/branches.

The production boss/queue tests now cover eight staggered launches, five-second fear, Rocket sound playback, 80 damage per blast, the exact five-stud boundary, three-second missile stun, new towers in the blast area, source cancellation, paused arrivals, queue promotion and the Summon follow-up. Client routing tests ensure normal Scream End does not erase missiles still in flight and cancellation does clear them. Existing regressions pass. All **6 changed/new game scripts compile**, and whitespace checks pass.

A Studio playtest is still needed to judge the authored Rocket mesh's front axis, trail appearance, cannon attachment and sound with the actual rig. Verify at normal and accelerated timescale, and kill Doombringer during windup and while missiles are airborne.
