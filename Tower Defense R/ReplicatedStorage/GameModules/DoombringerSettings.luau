-- Shared boss timings. Every duration/cooldown is in game seconds.
return {
 Recovery = 4,
 Order = {'Railgun', 'Slam', 'Minigun', 'Stomp', 'Summon'},
 RewardRatios = {0.85, 0.70, 0.55, 0.40, 0.25, 0.10},
 RewardPool = 17500,
 EnrageRatio = 0.30,
 LightningBuildTime = 0.15,
 NearDefeatRatio = 0.005,
 RageStunDuration = 5,
 Missiles = {
  Count=8, Damage=80, StunDuration=3, Radius=5, LaunchSpacing=0.08,
  FlightMin=3, FlightMax=4, HeightMin=55, HeightMax=80, Curl=8,
 },
 Abilities = {
  Railgun = {Cooldown=30, Animation='RailgunShot', Duration=1.35, ImpactAt=1.23, Freeze=true, Face=true},
  Minigun = {Cooldown=38, Animation='MinigunSpray', Duration=3.82, ImpactAt=0.30, ChannelEnd=3.50, Ticks=10, Freeze=true, Face=true},
  Scream = {Animation='Scream', Duration=1.88, ImpactAt=0.42, Freeze=true},
  Slam = {Cooldown=15, Animation='Slam', Duration=1.75, ImpactAt=1.19, Freeze=true, Face=true},
  Stomp = {Cooldown=32, Animation='Stomp', Duration=1.21, ImpactAt=0.67, Freeze=true, UnitDamage=100},
  Summon = {Cooldown=70, Animation='Summon', Duration=0.75, ImpactAt=0, Freeze=false},
 },
}
