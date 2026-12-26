# Batch 90: Crate preview centering and purchase flow

**Lobby only. No game-place changes.**

| Action | Studio path | Object type | Repository source |
|---|---|---|---|
| Update | ReplicatedStorage.GameModules.CratePreview | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CratePreview.luau |
| Update | ReplicatedStorage.GameModules.CrateOpening | ModuleScript | Tower Defense R (Lobby)/ReplicatedStorage/GameModules/CrateOpening.luau |
| Update | MainGUI.CrateInventory | LocalScript | Tower Defense R (Lobby)/StarterGui/MainGUI (THIS IS A SCREENGUI)/CrateInventory.client.luau |

Claim preview rotation uses the rig's HumanoidRootPart position (or PrimaryPart/model pivot fallback) instead of the full bounding-box center. Asymmetric accessories/effects therefore do not make the body orbit around an off-center point. The preview camera is centered on the same body axis; its framing allows for the skin's horizontal extent during a turn. The viewport model turns at **35 degrees per second**, increased from 20. Tune `CLAIM_ROTATION_SPEED` near the top of CrateOpening to change that speed.

The skin rising inside the crate translates from SkinSpawn to SkinDisplay while retaining the **SkinSpawn orientation**. It does not rotate to match a differently oriented SkinDisplay and does not spin after arrival. Its Idle animation is retained. After settling, the opening render callback does not repeatedly pivot this world model.

The revealed skin's name is written explicitly to **GameGUI.ClaimReward.SkinPreview.SkinName**, and that label is made visible. Existing fallback SkinName labels are still supported when the preferred label is absent. The claim button and viewport paths are unchanged.

Buying a crate prompts the configured developer product from **either the catalog or contents page**, preserving the page the player is on. It no longer changes pages or requires a preliminary View click. View/Back remains available for browsing contents and odds without ownership.

Chance labels use one decimal place followed by `% Chance`, for example **16.7% Chance**, **20.0% Chance** and **0.0% Chance**. Only displayed text is rounded; the server's selection pool and actual odds are unchanged. The contents description explains the rounding and that owned skins cannot drop.

All **118 test files pass**. The actual Inventory/opening/preview test now covers root centering through complete rotations with offset bounding boxes, 35-degree rotation speed, a fixed world-model orientation during/after the rise with differently oriented attachments, the exact SkinPreview.SkinName path, direct purchases from both pages, rounded chance labels and the existing claim/cleanup flow. All three changed runtime scripts compile and whitespace checks pass. Studio visual confirmation with the user's authored skin rigs remains necessary.
