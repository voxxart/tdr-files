-- Shared creation/launch allowlists. Keep this module identical in both places.
local Config={
 GamePlaceId=133424924811251,
 StoreName='TDRMatchmaking_v1',LeaseSeconds=180,StaleSeconds=90,HeartbeatSeconds=25,
 TicketSeconds=600,ArrivalSeconds=60,
 Modes={Casual=true,Easy=true,Normal=true,Hard=true},
 Sizes={Solo=1,Duo=2,Trio=3,Squad=4},
 MapRewards={['Very Easy']=0.75,Easy=0.90,Normal=1,Hard=1.1,Insane=1.2,Nightmare=1.5},
 Modifiers={
  ExtraLives={Name='Extra Lives',Bonus=-0.4},
  DeathWish={Name='Death Wish',Bonus=1},
  GenerousFarms={Name='Generous Farms',Bonus=-0.65},
  HalfCash={Name='Half Cash',Bonus=0},
  Inflation={Name='Inflation',Bonus=0},
  LastLife={Name='Last Life',Bonus=0.04},
  ['More Starting Cash']={Name='More Starting Cash',Bonus=-0.3},
  MoreHP={Name='Double HP',Bonus=0.06},
  NoWaveReward={Name='NoWaveReward',Bonus=0},
  ReducedPlacement={Name='Reduced Placement',Bonus=0.02},
 },
}
function Config.Validate(input,maps)
 if type(input)~='table' or not maps.Maps[input.Map] or not Config.Modes[input.Mode]
  or not Config.Sizes[input.Size] or (input.Visibility~='Public' and input.Visibility~='Private') then
  return nil,'Choose a valid map, mode, party size and visibility.'
 end
 local modifiers={}
 if input.Modifiers~=nil and type(input.Modifiers)~='table' then return nil,'Invalid modifiers.' end
 for key,value in input.Modifiers or {} do
  if not Config.Modifiers[key] or value~=true then return nil,'Invalid modifier selection.' end
  modifiers[key]=true
 end
 return {Map=input.Map,Mode=input.Mode,Size=input.Size,MaxPlayers=Config.Sizes[input.Size],Visibility=input.Visibility,Modifiers=modifiers}
end
function Config.Reward(settings,maps)
 local map=maps.Maps[settings.Map]
 local value=map and Config.MapRewards[map.Difficulty] or 1
 for id,enabled in settings.Modifiers or {} do if enabled and Config.Modifiers[id] then value+=Config.Modifiers[id].Bonus end end
 return math.max(0,value)
end
return Config
