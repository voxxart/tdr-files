# Batch 115: Dual/multi-handle bullet tracers

Update **Game → StarterPlayer.StarterPlayerScripts.TowerBullets** (LocalScript) from `Tower Defense R/StarterPlayer/StarterPlayerScripts/TowerBullets.client.luau`.

The bullet client previously resolved a single Weapon.Handle and emitted one tracer. It now collects the primary weapon's numbered handles and emits a simultaneous visible volley for each Attack event.

- The primary weapon can be Weapon or lowercase weapon.
- The first gun uses Handle1 when present and valid, otherwise Handle. If both names exist, the first gun is emitted once.
- Handle2, Handle3 and Handle4 are also supported, including the existing four-barrel primary-weapon layout.
- Each handle uses its own Barrel Attachment.WorldPosition, with the handle's Position as fallback.
- Missing/non-BasePart handles are skipped. Attachment/handle/weapon changes inside an upgraded model are picked up on the next attack.
- Distance culling is performed per muzzle origin, so an out-of-range handle does not suppress a visible second handle.

Reusable per-tower arrays and a fixed set of direct-child lookups avoid descendant scans, per-shot tables and per-tower listeners. The existing part pool, batched movement, pause/Low VFX behavior and hard visual caps remain in use. Before drawing a volley, the client checks that token/active-part capacity can fit the whole visible group. A constrained budget skips that volley rather than consistently drawing only its first barrel.

This is client presentation only. No damage, targeting, server attack timing, animation, muzzle-flash or sound source is changed. No new script, remote, UI or asset is required. The unrelated unpublished Game admission changes are not part of this batch.

The actual tracer pool test and expanded client execution check pass. Coverage includes single handles, Handle/Handle1 aliases, both dual layouts, four numbered handles, upgrades/replacements within one weapon, changing Barrel attachments, per-origin culling, full-volley token/part limits, invalid/missing handles, lowercase weapon, damage-type filtering, pause, Low VFX, match end and listener cleanup. The existing pool check also runs 48,000 synthetic emission attempts while validating allocation/reuse bounds; this is not a Studio performance benchmark. TowerBullets compiles and whitespace checks pass.

In Studio, test the actual affected tower/skin and confirm both Barrel attachments are positioned at their gun tips. If no Barrel attachment is provided, the tracer begins at that handle's center.
