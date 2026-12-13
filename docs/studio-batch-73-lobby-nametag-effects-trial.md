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

- **Sunset**: the text gently moves up/down by at most 1.8 UI pixels with a subtle 0.35-degree sway. This trial moves the complete text layer; it does not separate individual letters.
- **Developer**: a small text jitter with faint cyan/pink offsets for about 0.1 seconds every 3 seconds. The main text remains readable throughout. Overhead display name and visible Developer rank both animate.

The same effects appear in the shop's avatar/name previews. Existing access rules still determine which cards can be seen/equipped; this trial does not grant Developer or Sunset automatically.

## Tuning/removal

The two settings are in the **Lobby** Nametags module:

```lua
Sunset = {
    Effect = {Type="Wave", Speed=1.1, Amplitude=1.8, Rotation=0.35},
    -- existing fields
},
Developer = {
    Effect = {Type="Glitch", Interval=3, Duration=0.1, Amplitude=1.4},
    -- existing fields
},
```

Speed is wave cycles per second; Amplitude controls movement; Interval and Duration are seconds. Reduce Amplitude for a calmer effect. Remove a tag's Effect field and restart/publish the Lobby to disable its animation. Other nametags have no new effect.

## Rendering and cleanup

The server marks the appropriate labels using the `LobbyNametagEffect` CollectionService tag plus a `LobbyNametagKey` attribute. ShopSystem marks its local previews the same way. The client bootstrap finds existing/future tags and handles flair changes, respawns and removals.

A single shared client RenderStepped connection updates effects at up to 30 Hz. Hidden/offscreen/clipped labels and overhead tags farther than 140 studs rest at their normal position; distance culling stops the effect rather than hiding the name. The existing BillboardGui visibility/distance rules remain effective. Auto-sized text labels use rotation instead of translation to avoid layout feedback.

Local child TextLabels render the effect while the source's native text is temporarily hidden. The source text, font, gradient and stroke styles are mirrored; its layout position stays intact. Wave uses one text layer; glitch uses three. Font/gradient changes sync to the layers, and switching to a normal tag restores the original text/stroke transparency and clipping settings. Destroying labels disconnects their listeners, and the animation worker stops when no effect labels remain. No Lighting/post-processing effects, text scrambling or replicated frame-by-frame updates are used.

## Verification

Automated checks execute the actual animator, discovery script and server/shop registration code: effect bounds, occasional readable glitches, Unicode/RichText and font preservation, gradient/stroke synchronization, one shared animator, hidden/distant rest, changing to a normal tag, preview binding, destruction cleanup and unchanged prices/access types.

In Studio, inspect Sunset and Developer in the shop, equip each, view another player's tag, switch to Default, respawn, and close/reopen the shop. Judge the trial's appearance in Roblox; the local Luau runner verifies behavior and cleanup, not the final rendered look.
