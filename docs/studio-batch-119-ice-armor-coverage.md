# Batch 119 — Ice coverage on detailed enemies

Game place only. Update one ModuleScript:

`ReplicatedStorage.GameModules.EnemyFreezeVisuals`

## Changes

- Raised the source-part coating limit from 18 to 64 per enemy, so layered armor and accessories are less likely to be left bare.
- Standard R6/R15 body parts retain priority. Other visible pieces are ranked by surface area, so large exterior armor is coated before tiny decorative pieces when a limit is needed. Names that merely contain “arm” no longer give small weapon decorations limb priority.
- Coating padding now includes a fraction of the original part's dimensions, in addition to the existing small surface padding. Large plates receive a proportional layer; MeshPart, SpecialMesh and union silhouettes are retained.
- Ice clones clear MaterialVariant and LocalTransparencyModifier so authored armor materials or local visibility settings cannot override the ice's material/visibility. Original enemy parts are not modified.
- Crystals are capped at six per enemy and use only spare capacity after body coatings. A tight global budget can reduce crystals before dropping body coverage.
- The global maximum remains 512 ice parts, 32 coated enemies, two build attempts per frame, and 300 studs of visibility. A new 72-part construction budget per frame defers another detailed rig until a later frame rather than creating a large burst of objects. Existing smooth thawing, animation-following welds, and cleanup remain.

## Tuning

`EnemyFreezeVisuals.Settings` exposes `MaxPartsPerEnemy`, `MaxCrystalsPerEnemy`, `BuildPartsPerFrame`, `SurfacePadding`, `RelativePadding`, and `MeshPadding`. Keep the per-frame part budget large enough for the desired maximum coating count plus crystals.

## Verification

The actual freeze-presentation test passes, including complete coverage of a 46-part armored fixture, proportional padding on a large plate, retained source materials, cleared cloned material/visibility overrides, large-armor priority under the cap, global/model/frame budgets, deferred builds, smooth melting, streaming/removal cleanup, and existing frost-animation checks. The module compiles and whitespace checks pass.

The screenshots' exact enemy assets are not in this checkout; check their final appearance in Roblox Studio. Rigs beyond the configured part/global limits can still have reduced coverage.

Older unpublished loading/admission changes are excluded from this batch.
