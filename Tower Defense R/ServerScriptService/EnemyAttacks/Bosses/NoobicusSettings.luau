-- All times are GAME seconds. Animation playback is fitted to Duration.
-- Animation names are children of the boss's Animations folder.
-- Dedicated AirStrike/Shield animations are optional; Summon is the fallback.
return {
 Recovery=2,
 Order={'AirStrike','Summon','Stomp','Shield'},
 Abilities={
  AirStrike={Cooldown=20,Animation='AirStrike',Fallback='Summon',Duration=5,ImpactAt=3},
  Summon={Cooldown=25,Animation='Summon',Duration=1.5,ImpactAt=0.75},
  Stomp={InitialDelay=6,Cooldown=35,Animation='Stomp',Duration=2,ImpactAt=0.97,UnitDamage=100},
  Shield={Cooldown=45,Animation='Shield',Fallback='Summon',Duration=6,ImpactAt=0.5},
 },
}
