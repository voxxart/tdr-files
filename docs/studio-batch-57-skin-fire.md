# Batch 57: skin-specific enemy fire

- Add `ReplicatedStorage.GameModules.SkinBurnEffects` as a **ModuleScript**.
- Replace `StarterPlayer.StarterPlayerScripts.Animations` (**LocalScript**).
- Under the existing `ReplicatedStorage.Particle` **Folder**, add `TowerVFX` (**Folder**), then `Flamethrower` (**Folder**).
- Put **ParticleEmitters** directly inside `Flamethrower`, named exactly after the tower's `AppearanceName` skin, including `Default`.

Repeated hits refresh the existing enemy emitter for that skin rather than cloning another one. Different skins can coexist. Missing skin emitters fall back to `Default`, then the existing `Particle.Burn`. Fallback users share the default emitter. A single client cleanup loop removes expired effects and effects belonging to removed enemies; no additional server instances or remotes are used. Damage and burn stacking rules are unchanged.

Test multiple same-skin flamethrowers firing at one enemy, then mixed skins. Check that only one emitter per skin exists inside the enemy Hitbox and that they clean up after burning or enemy removal.
