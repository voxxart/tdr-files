# Batch 70: Matchmaking lobby browser

**Lobby place only.** Game-place files and MatchmakingConfig do not change in this batch. The existing party launch/admission system remains in use.

## Studio installation list

| Action | Studio path | Type |
|---|---|---|
| Add | ReplicatedStorage.GameModules.MatchmakingBrowserModel | ModuleScript |
| Add | ReplicatedStorage.GameModules.MatchmakingBrowserUI | ModuleScript |
| Add | ServerScriptService.Matchmaking.Regions | ModuleScript |
| Add | ServerScriptService.Matchmaking.Browser | ModuleScript |
| Update | ServerScriptService.Matchmaking.Party | ModuleScript |
| Update | ServerScriptService.Matchmaking.Service | ModuleScript |
| Update | MainGUI.MatchmakingController | LocalScript |

Use `StarterGui/MainGUI (THIS IS A SCREENGUI)/Matchmaking.client.luau` for MatchmakingController. Keep that name distinct from the Matchmaking Frame. Existing ShopServer and ShopSystem do not need replacement; ShopServer already starts the service.

Service creates **ReplicatedStorage.MatchmakingBrowse (RemoteFunction)** automatically. Existing MatchmakingRequest/MatchmakingState handle joining and party updates. No datastore schema or saved filter settings are added.

## UI hierarchy

The existing SelectionScreen.Options.Lobbies.Button opens Matchmaking.LobbyViewer. Root Matchmaking.Options.Lobbies is also accepted when those options are at the root.

Inside LobbyViewer:

- **ViewLobbies (Frame)**: UIGridLayout and Template. The grid's CellSize, CellPadding, FillDirection, FillDirectionMaxCells and optional UIPadding determine how many complete cards fit. The controller sets SortOrder to LayoutOrder for consistent pages. Keep Template hidden.
- **Template (Frame)**: Icon (ImageLabel; MapImage also accepted), MapName (TextLabel), Gamemode (TextLabel), PlayerCount (TextLabel), Interact (ImageButton), Full (Frame), JoinHover (Frame or CanvasGroup). Optional LobbyName and Difficulty labels are populated if present.
- **ErrorCodes.Error.ErrorLabel (TextLabel)** displays no-lobbies and loading-failure messages. ViewLobbies hides while ErrorCodes is shown.
- **PageButtons**: BackPage.Button, ForwardPage.Button, Page (TextLabel, or container with a TextLabel).
- **Options**: Back.Button, CodeJoin.Button, Filters.Button, RegionSelection.Button.
- **CodeJoiner**: CodeInput (TextBox), Join.Button, Back.Button.
- **Filters.SettingsArea.GeneralSettings**: Gamemode.ButtonSection has Any/Casual/Easy/Normal/Hard; LobbySize.ButtonSection has Any/Duo/Trio/Squad (Sqaud also accepted); Modifiers.ButtonSection has Any/On/Off. Each option has Button. Filters.Close closes only this panel; a direct GuiButton or container with Button is accepted.
- **Regions.SettingsArea.GeneralSettings**: NA, SA, EU, AS, OC, ME, AF, Any, each containing Button. Regions.Close closes only this panel.

Every lobby is registered with the host's **username**, not display name. Each card clone uses that username as its Name; the backend retains a separate unique ID to identify the actual party. MapName displays `Map (Nx Rewards)`, Gamemode displays the selected mode (for example HARD MODE), and PlayerCount displays current/max. Optional Difficulty displays map difficulty. Hover fades JoinHover in/out; Interact remains the actual click target, including on touch devices.

The browser stores metadata for at most two pages and only creates cards for the visible page. Counts change in place; unchanged rows are reused. Removed rows compact the list, pulling later entries into earlier free slots. The page number clamps when page two disappears. Closing the browser destroys its cards; reopening fetches fresh results. Viewport resizing recalculates capacity and debounces network refreshes.

## Public/private and full lobbies

The directory contains only public, open, non-solo parties with a free slot and a recently seen host. Private and solo parties never appear. Full, closed or launching records are excluded; launching hides the listing as soon as Start begins reserving a match. If reservation fails and the party opens again, its listing returns.

A displayed card can fill between refresh and click. The server repeats the capacity check atomically. A rejected full row shows Full and disables Interact before the next refresh removes it. Cards never authorize joining by themselves.

CodeJoiner uses the existing private-code backend, accepting uppercase/lowercase and surrounding spaces. Invalid/missing/expired/unavailable codes show **No lobbies found** through the existing error presentation. A valid but full party still reports that it is full. Join success opens LobbyView with the existing player slots and cross-server profile cards.

Host kicks carry a distinct reason, close matchmaking (and a temporarily open profile card), and show **You were kicked from the lobby.** under MainGUI.Messages. Existing Error/Message/Template UI is reused if available; otherwise a temporary text label is created there. A normal member leaving does not produce a kick message. Old network replies cannot reopen a kicked lobby.

## Region and filters

Roblox LocalizationService supplies the player's country once per Lobby session. Regions maps the country into NA/SA/EU/AS/OC/ME/AF. A party's region is the host's region. This is **player geography**, not a claim about the physical source or reserved server's datacenter location. No outside IP/geolocation service is used. Unknown countries or a failed lookup fall back to ANY rather than guessing a region.

The server publishes the coarse region as the read-only MatchmakingRegion player attribute. The default filter uses that region. ANY includes all regions; mode, size and modifier-presence filters combine. Empty local-region results display `No Active Lobbies in Your Region (NA)` (using the selected region); ANY displays `No Active Lobbies`.

Filters stay local to the client and reset to Any mode/size/modifiers plus the player's default region whenever a party is joined or created. They are never saved to playerData. Region lookup caches are cleared when the player leaves.

## Performance and consistency

The browser refreshes every **5 seconds while visible**, with a separate rate-limited read remote so browsing does not hold the party action lock. Regional MemoryStore reads are shared across local viewers for five seconds. Reads stop when enough matches fill two pages; each regional scan is bounded to **500 candidates** to avoid unbounded work in very large experiences. At most 40 cards fit a page in the current safety cap (80 metadata rows returned). These limits live in MatchmakingBrowserModel / Browser and can be tuned if the experience grows.

Public metadata indexes have the same short lease as the party records, renewed by the host's existing heartbeat. Index rows contain public settings/counts, username and region; no private invite code, teleport access code or profile data is exposed. Versioned tombstones prevent delayed updates from resurrecting a full, closed or launching listing. A stale/crashed host is filtered out even if its index lease has not expired. No datastore calls or per-frame polling are added.

## Validation and live checks

Automated tests execute country mapping/fallback, session lookup caching, cross-server directory reads, private/solo/full/launch/stale exclusion, all filters, two-page bounds/compaction, stale-version protection and public metadata privacy. UI tests run the actual controller against the supplied hierarchy, including card reuse, hover tweens, page navigation, filter/region panels, code joining, full-row guards, reset behavior and cleanup. Party/client tests cover username registration, exact invalid-code errors, cross-server kicks, normal leave and late-state protection.

Still verify in a published Roblox test experience: hosts in separate Lobby servers, region selection, actual private codes, full-party races, starting/disbanding while someone browses, kick messages with profile open, desktop/touch joins, and your grid dimensions on small screens. Local Luau tests cannot validate Roblox's live LocalizationService, MemoryStore quotas, or end-to-end teleport behavior.

## Leave/join transition follow-up

**Lobby only:** update `MainGUI.MatchmakingController` (**LocalScript**) and `ServerScriptService.Matchmaking.Service` (**ModuleScript**). No new objects or game-place updates are needed.

On a new accepted membership, the client commits the new lobby before visibility callbacks run, rebuilds its player slots, explicitly opens LobbyView, and then resets the hidden browser. Slot hover/loadout/kick connections are disconnected when that membership ends, while normal roster updates continue reusing the current widgets.

Close events now carry the party version. The client keeps a bounded history of closed versions rather than permanently blocking the last lobby ID: stale snapshots and late leave/kick events are ignored, but a server-accepted later rejoin works. Tests exercise the actual main/browser controllers through join → leave → different-host join, a smaller second party, repeated membership pushes/RPC replies, and rejoining the same party. They also check that an old close cannot close a newer membership and a late join reply cannot undo a kick.
