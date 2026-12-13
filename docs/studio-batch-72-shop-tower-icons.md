# Batch 72: Grouped tower shop button icons

**Lobby only.** Update `ShopSystem` (**LocalScript**, repository source `StarterGui/ShopSystem.client.luau`). No game-place scripts change.

The button template at `GUI.Shop.Towers.TowerArea.ScrollingFrame.Template` needs a direct child named **Icon**, an **ImageLabel** (ImageButton is also supported). Its position, size and other styling remain authored in Studio. Cloned buttons stay in their existing ShopLayout group frames.

The script loads the existing `ReplicatedStorage.GameModules.TowerIcons` ModuleScript. It puts the equipped skin's IconID in each button's Icon.Image when that icon exists, otherwise the tower's base IconID. TowerShop.ImageAsset is the last fallback. Numeric IDs receive the rbxassetid:// prefix; already formatted asset strings are preserved.

The old ViewportFrame is removed from the tower-button template before cloning. Grouped tower cards no longer clone models, create cameras, run preview animations or wait for a tower model to load. Icon refreshes run on initial construction, shop reopening, equip/unequip, and authoritative UpdateDataUI updates. The change is scoped to the grouped TowerArea buttons.

The existing catalog currently has no base icon or ImageAsset for **Chiller**. Add its asset ID under `TowerIcons["Chiller"]["Chiller"].IconID` to display that tower; this batch does not invent or upload an icon asset. Skins without a dedicated icon use the base tower's icon.

Validation: the full ShopSystem compiles, and its actual icon/refresh functions were executed for base icons, selected skin icons, missing-skin fallback, unequip and refresh without a viewport model. In Studio, check the grouped buttons and equip/unequip a skin to verify the authored Icon placement.
