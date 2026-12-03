# Batch 67: optional enemy kill cash rewards

## Game place only

- **Add ModuleScript:** `ServerScriptService.EnemySystem.DeathReward`
- **Update ModuleScript:** `ServerScriptService.EnemySystem.EnemyService`
- **Update ModuleScript:** `ServerScriptService.EnemySystem.EnemyProxyFactory`
- **Add LocalScript:** `StarterPlayer.StarterPlayerScripts.EnemyReward`

No Lobby scripts change. Remove/disable any older EnemyReward LocalScript if you already installed the pasted example manually, so one event cannot produce duplicate popups.

## Enemy/template setup

```text
ReplicatedStorage.Mobs.<Enemy>
  EnemyStats (Folder)
    Reward (IntValue) = 300
```

Reward is a total match-cash bonus, split equally among connected players with a numeric Cash value. Whole-cash shares are rounded down: 100 / 3 pays 33 each, leaving one unawarded. Missing, zero, negative, or non-IntValue rewards produce no payout. Rewards smaller than the recipient count have a zero share and produce no popup.

Only EnemyService.OnDeath triggers payment, before the enemy model is removed. Reaching the base, external removal, despawning, and match cleanup do not pay. Reentrant death notifications cannot pay twice. Cash is server-owned; neither the popup nor a client request can grant money. The bonus is additional to existing hit/kill cash and bounties, and is not credited as eco-tower income. No saved Coins/Gems/EventCurrency are changed.

Lightweight proxies already clone EnemyStats, so EnemyStats.Reward survives without creating a separate Config folder.

## Client assets and feedback

Provide `ReplicatedStorage.Particle.CashReward` (**BillboardGui**), or use the example's `ReplicatedStorage.Particles` folder. Its amount TextLabel may be named Cash, Amount, Reward or Text (otherwise the first TextLabel is used).

`ReplicatedStorage.Events.EnemyReward` (**RemoteEvent**) is created automatically. Each recipient receives only their own share and the captured death position. The client clones the BillboardGui onto an invisible local anchor, displays +$share, pops in, holds, rises/fades, and removes it. At most 32 popup anchors are active per client; excess visual popups are skipped while all server cash still pays. Cleanup is scheduled before animation work and script destruction removes active anchors and disconnects the listener.

The server also uses the existing optional `Events.TowerEffects.FarmOrbs` RemoteEvent to send one Coin orb to each recipient through the existing TowerEffects/Orbs presentation. No new server visual parts or per-enemy connections are added.

## Validation

- Actual EnemyService integration with 5,000 lightweight runtimes: EnemyStats.Reward survives proxy cloning, a kill pays once, and base entry/external removal do not pay.
- Actual reward module: 100 / 3 equal split, duplicate calls, invalid/missing rewards, no eligible recipients, and recipient-only notifications.
- Actual client popup: label/position, pop/fade, simultaneous-instance cap, expiry capacity release, and script teardown.

Studio-test solo and multiplayer with a Reward enemy, then let the same enemy reach the base. Verify the cash increase and the per-player popup amount (including a total that does not divide evenly).
