# Batch 73: Lobby nametag effects trial

**Lobby only. Do not copy these changes into the game place.**

## Studio list

| Action | Studio path | Object type |
|---|---|---|
| Add | ReplicatedStorage.GameModules.NametagEffects | ModuleScript |
| Add | StarterPlayer.StarterPlayerScripts.NametagEffects | LocalScript |
| Update | ReplicatedStorage.GameModules.Nametags | ModuleScript |
| Update | ServerScriptService.Nametag | Script |
| Update | ShopSystem | LocalScript |

ShopSystem's repository source is `StarterGui/ShopSystem.client.luau`. No manual GUI layers, new remotes, ownership grants, prices or playerData fields are required. Your latest Sunset and other nametag definitions/styles are retained.

## Trial appearance

- **Sunset**: individual letters ride a broad traveling wave, up/down by at most 2.6 UI pixels. The default 0.28 cycles/second gives a roughly 3.6-second cycle, with one wavelength spanning 14 letters. Unicode grapheme clusters (including combining marks) move together.
- **Developer**: static-style bursts with seven horizontally displaced text bands, 14 changing thin noise strips, and faint cyan/pink fringes. Each burst lasts about 0.45 seconds every 3.2 seconds, with distortion patterns changing at 16 Hz. The intact text is shown between bursts. Overhead display name and visible Developer rank both animate.

The same effects appear in the shop's avatar/name previews. Existing access rules still determine which cards can be seen/equipped; this trial does not grant Developer or Sunset automatically.

## Tuning/removal

The two settings are in the **Lobby** Nametags module:

```lua
Sunset = {
    Effect = {Type="Wave", Speed=0.28, Amplitude=2.6, Wavelength=14},
    -- existing fields
},
Developer = {
    Effect = {Type="Glitch", Interval=3.2, Duration=0.45, Amplitude=3.2, Bands=7},
    -- existing fields
},
```

Speed is wave cycles per second; Wavelength is the number of letters per wave; Amplitude controls movement; Interval and Duration are seconds; Bands controls horizontal glitch slices (clamped to 3–10). Reduce Amplitude for a calmer effect. Remove a tag's Effect field and restart/publish the Lobby to disable its animation. Other nametags have no new effect.

## Rendering and cleanup

The server marks the appropriate labels using the `LobbyNametagEffect` CollectionService tag plus a `LobbyNametagKey` attribute. ShopSystem marks its local previews the same way. The client bootstrap finds existing/future tags and handles flair changes, respawns and removals.

A single shared client RenderStepped connection updates effects at up to 30 Hz. Hidden/offscreen/clipped labels and overhead tags farther than 140 studs rest at their normal position; distance culling stops the effect rather than hiding the name. The existing BillboardGui visibility/distance rules remain effective. A fixed transparent fragment container keeps animated offsets out of the source label layout.

Local child TextLabels render the effect while the source's native text is temporarily hidden. Each letter/band clips a full copy of the native text, preserving font sizing, alignment and continuous gradient coordinates; the source layout position stays intact. Only active gradients are copied into fragments. Wave uses one clip per grapheme, capped at 48, plus an intact fallback label. Glitch uses a fixed pool of band clips, colored fringes and thin static strips. Font/gradient changes sync to the layers, and switching to a normal tag restores the original text/stroke transparency and clipping settings. Destroying labels disconnects their listeners, and the animation worker stops when no effect labels remain. No Lighting/post-processing effects, text scrambling or replicated frame-by-frame updates are used. Wave widths are measured asynchronously through TextService only when needed, cached by font/text (up to 128 entries), and reused on resize. The native intact text stays visible while loading fonts or if a layout cannot be measured safely; stale async work cannot recreate removed effects.

## Verification

Automated checks execute the actual animator, discovery script and server/shop registration code: independent letter phases and slower wave movement, reusable static bands/noise, async font cancellation/fallback, Unicode/RichText and font preservation, gradient/stroke synchronization, one shared animator, hidden/distant rest, changing to a normal tag, preview binding, destruction cleanup and unchanged prices/access types.

In Studio, inspect Sunset and Developer in the shop, equip each, view another player's tag, switch to Default, respawn, and close/reopen the shop. Judge the trial's appearance in Roblox; the local Luau runner verifies behavior and cleanup, not the final rendered look.

## Per-letter wave and static refinement

For this follow-up, update only these **Lobby ModuleScripts**:

- `ReplicatedStorage.GameModules.NametagEffects`
- `ReplicatedStorage.GameModules.Nametags`

The existing client bootstrap, Nametag server Script and ShopSystem integration from the first trial remain installed. No game-place files change. Evaluate the actual wave and static appearance in Roblox before choosing the final intensity.
