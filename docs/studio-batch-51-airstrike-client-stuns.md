# Batch 51: remove permanent client-only airstrike stun markers

- [ ] Replace **LocalScript** `StarterPlayer.StarterPlayerScripts.NoobModeAbilitiesVFX`.
- [ ] Replace **ModuleScript** `ServerScriptService.EnemyAttacks.Bosses.Noobicus`.

Keep StunLifetime and TowerServer from batch 50. Restart the play session: already-created local markers from an older script will otherwise remain in that client until it restarts.

The airstrike VFX script was creating NumberValues named Stunned locally inside tower Configs without expiry. The server cannot see or destroy client-only instances, while the local ability guard sees them and refuses activation. The VFX script now creates no gameplay stun state and uses a captured transform for its explosion visuals.

The server applies a five-second stun through StunLifetime to surviving primary/splash targets that it actually hits, matching its five-stud splash damage radius. Client explosion size remains cosmetic. Shield handling and cleanup remain in the shared tower stun system, and expiry survives Noobicus dying. Fatal hits do not add a new stun to a dead tower.

Test a tower surviving the primary strike and a nearby splash hit, wait five game-speed-adjusted seconds, and verify both attacks and abilities resume. Kill Noobicus before expiry too. Automated coverage executes actual airstrike damage/stun application and source-death cleanup, and runs the client explosion without any Towers folder or permission to create gameplay values.
