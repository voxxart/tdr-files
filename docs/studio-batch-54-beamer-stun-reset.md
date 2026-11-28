# Batch 54: Beamer loses its lock immediately when stunned

Replace both **ModuleScripts**:

- [ ] `ServerScriptService.TowerSystem.CombatScheduler`.
- [ ] `ServerScriptService.TowerSystem.Phaser`.

Restart the play session. No new runtime scripts, values or events.

The scheduler now allows Beamer's stun cleanup to run before ordinary stun/pause suppression. On the first stunned tick, Beamer enters its existing Cooldown/overcharge phase, clears its target and shot/ramp timers, restores its current TowerData base damage, updates state BoolValues and sends LostTarget so the client stops the beam/loop animation.

Repeated ticks during the same stun do not restart overcharge or resend LostTarget. Once the stun ends and normal overcharge has elapsed, Beamer returns to StandBy and must acquire a target and complete a fresh charge before locking again. An upgrade's latest base damage remains respected. Charging is interrupted too, and cleanup still runs if the game is paused. Other towers keep normal stun suppression.

Test stun during a locked beam and during charging, long/short stuns, pause/resume, upgrades during a lock, and recovery onto a living target. Automated coverage executes the actual Phaser through CombatScheduler and checks lost-target notification count, target/ramp/timer cleanup, stable cooldown and fresh acquisition/charging. Studio verification is needed for the existing overcharge/end animation.
