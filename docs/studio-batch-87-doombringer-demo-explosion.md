# Batch 87: Doombringer missile DemoExplosion

**Game place only.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ReplicatedStorage.GameModules.DoombringerMissileVisuals | ModuleScript | Tower Defense R/ReplicatedStorage/GameModules/DoombringerMissileVisuals.luau |

Missile impacts now clone **ReplicatedStorage.Particles.DemoExplosion** instead of creating the generic orange sphere. The existing singular Particle.DemoExplosion path is supported as a fallback. Use the existing DemoExplosion model with **Inner**, optional **Outer**, the **Inner.Explosion** Sound and its ParticleEmitters.

The effect is translated so Inner is exactly at the authoritative impact position, preserving authored part orientations and relative layout. Inner/Outer use the existing short explosion pulse sized to the missile radius, then the visible parts and lights are hidden. Every ParticleEmitter in the clone has continuous emission disabled and emits **15 particles once**. Inner.Explosion starts from the beginning once per impact, with looping disabled on the clone. Original asset properties remain untouched.

The model remains long enough for particles and sound to finish: at least 4.35 real seconds, extended for longer authored particle lifetimes or audio. A sound whose duration loads late can extend cleanup without a loading wait or an extra event connection. Real-time tail cleanup prevents accelerated timescale from truncating the sound/particles. Source removal, explicit cancellation, match end and script teardown still clear owned effects.

Cloned physical parts are anchored, noncolliding, nontouching and nonqueryable, and cloned Scripts/LocalScripts are removed. Missing optional sound/emitters do not block the impact. A missing/unsupported DemoExplosion skips only the cosmetic explosion; the spent missile is still retired and authoritative damage remains unchanged. The existing 32-impact visual cap and shared heartbeat remain.

No server script, damage/radius/stun setting, missile speed/path, cannon sound or other client script changes. Keep the previously published versions installed.

Validation executes the actual path/visual modules and covers model placement, original-template preservation, one sound playback from time zero, 15 particles per emitter, no continuous emission, inner/outer pulse, safe part flags, full particle/audio tails, late sound loading, missing assets and cleanup. All **115 test files pass**, the changed ModuleScript compiles, and whitespace checks pass. A Studio test is still needed to confirm the authored DemoExplosion appearance and audio assets.
