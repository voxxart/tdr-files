# Batch 59: unified map/modifier VoteMenu

## Scripts

- **Update ModuleScript:** `ServerScriptService.Main.Round`
- **Add ModuleScript:** `ServerScriptService.Simulation.LobbyVoteState`
- **Update LocalScript:** `StarterGui.GameGui.GameController`
- **Add LocalScript:** `StarterGui.GameGui.LobbyVoting`

## Authored UI

All names are case-sensitive. Keep the existing mode voting UI; difficulty selection still follows map/modifier voting.

```text
GameGui
  VoteMenu (Frame)
    MapFrame (ScrollingFrame)
      <exact server map name> (Frame)
        Button (TextButton or ImageButton)
    ModifierFrame (ScrollingFrame)
      <exact server modifier name> (Frame)
        Button (TextButton or ImageButton)
    VoteTemplate (ImageLabel, initially hidden)
      <authored UIStrokes; nested strokes are supported>
    Menus (Frame)
      MapVoting (Frame)
        Button (TextButton or ImageButton)
      ModifierVoting (Frame)
        Button (TextButton or ImageButton)
    ReadyUp (Frame)
      Button (TextButton or ImageButton)
      TextArea (Frame)
        TextLabel (TextLabel)
        UIStroke
          Default (UIGradient)
          Ready (UIGradient)
    Timer (TextLabel, optional; existing GameGui.Info.Timer.Count still updates)
```

Size VoteTemplate for a small headshot inside the option card. Markers are direct children of their chosen card; avoid a UIListLayout/UIGridLayout inside those cards that would reposition the markers. The ScrollingFrames can keep their layouts. One marker per player **per ballot** is retained across page switches. Changing votes removes the old marker and animates its replacement; the local choice gets a white button border. Markers use random contained positions, refresh containment on resize, and reuse cached avatar headshots.

Stroke colors are assigned by the server's first-vote order across the menu and remain stable when players change choices: red, cyan, green, red. These repeat if more than four players join. MapFrame opens first each voting session.

Ready-up is irreversible during the ballot, but players may still change map/modifier choices. The 60-second countdown uses real seconds and ignores match timescale. Solo ready-up caps the remaining timer at five seconds. Each multiplayer ready-up subtracts eight seconds if at least eight remain; the final ready-up instead caps remaining time at four seconds. No ready-up extends a shorter timer. Leaving players lose their votes/readiness and are removed from the denominator; joining players can vote and ready within the existing deadline.

The server creates `LobbyVoteState` (**RemoteEvent**), `LobbyVoteReady` (**RemoteEvent**), and `LobbyVoteSnapshot` (**RemoteFunction**) in `ReplicatedStorage.Events`. Keep existing VoteForMap/VoteForModifier remotes. No manual remote creation is required.

The retired `GameGui.Voting`, `GameGui.ModifierVoting`, and `GameGui.GameSelectionControls` frames may be removed after installing both client scripts; they are hidden if still present. Their old handlers were removed from GameController. Do not remove GameGui.ModeVoting.

## Testing

Test solo readiness and a multiplayer server: first-page opening, one head per player per ballot, stable stroke colors, changing votes, switching pages, ready gradients/counts, late joins/leaves, invalid and late ballot rejection, all-ready timing, and the transition into the existing map/mode flow. Head placement is randomized independently on each client; choices/colors are authoritative and identical.
