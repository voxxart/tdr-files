# Batch 114: Profile header display name and username

Update **Lobby → StarterPlayer.StarterPlayerScripts.ProfileCards** (LocalScript) from `Tower Defense R (Lobby)/StarterPlayerScripts/ProfileCards.client.luau`.

PlayerInfoArea.PlayerName now shows **DisplayName (@Username)** when DisplayName is nonempty and differs from Username. If it is missing, empty or identical to Username, the label shows only Username. The old 's Profile suffix is removed. Existing local and cross-server profile responses already supply DisplayName, so no server update is needed.

The existing profile-renderer execution test passes for distinct, matching, missing and empty display names across direct/nested layouts, world clicks, touch input, cross-server profiles and refreshes. ProfileCards compiles and whitespace checks pass. No other runtime script needs updating.
