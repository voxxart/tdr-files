# Batch 71: Tree shield stun blocking and cleansing

**Game place only.** No Lobby files, new objects or configuration values are required.

Update:

- `ServerScriptService.Main.TowerServer` — **ModuleScript**
- `ServerScriptService.TowerSystem.Supports.Tree` — **ModuleScript**

A Tree shield consumed by damage or a stun now clears all current numeric Stunned markers from the protected tower's Config, the owned stun deadlines/state, and the stun system's dizzy effect. This includes overlapping stuns and a stale StunnedUntil attribute. Other statuses, such as Config.Disabled, remain unchanged.

Combined damage/stun hits work in either order. Damage-first hits restore HP as before and suppress a stun added during that same damage dispatch. Stun-first hits retire stun protection immediately, retain HP protection just long enough for the following damage, then remove the shield. Multiple Tree shields continue to be consumed together. These dispatch guards are event-driven, not a timed post-break immunity buff; a later unshielded hit can damage/stun normally.

Provider cleanup (selling/destroying/corrupting a Tree) still removes its shields without granting a cleanse. Shield regeneration, range, healing values and animations are unchanged. Shield expiry/cleanup does not depend on an attacking boss remaining alive. No additional heartbeat worker or remote is added.

Tests combine the actual Tree health listener, shield registry and stun hooks. They cover damage-first and stun-first hits, multiple shields, duplicate/prior stuns, stale attributes, dizzy cleanup, unrelated Disabled preservation, visual-cleanup errors, deferred engine signals, later independent stuns and refreshing the same marker before a deferred blocked-marker cleanup.

In Studio, verify Tree against Noobicus airstrike/stomp, Noob Juggernaut, and Swordmaster/Doombringer stun-first attacks. Also verify a tower already stunned before receiving a shield, and a later attack after that shield has broken.
