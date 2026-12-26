"""Execute actual datastore payout logic for victories, losses and reducing modifiers."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/ServerScriptService/Datastore.server.luau').read_text()
a=s.index('local function saveData(');b=s.index('GetMedalStatus.OnServerInvoke',a)
policy=(root/'Tower Defense R/ReplicatedStorage/GameModules/ModifierRewardPolicy.luau').read_text()
hidden=(root/'Tower Defense R/ReplicatedStorage/GameModules/HiddenWaveRules.luau').read_text()
profile=(root/'Tower Defense R/ReplicatedStorage/GameModules/CrateProfile.luau').read_text()
code='local CrateProfile=(function()\n'+profile+'\nend)()\n'+'local HiddenRules=(function()\n'+hidden+'\nend)()\n'+r'''
local ModifierRewards=(function()
'''+policy+r'''
end)()
local QuestMetrics={Commit=function() end}
local QuestEngine={Ensure=function() end}
local QuestCatalogs={}
local os={time=function() return 0 end}
local enabled={}
local mods={GetChildren=function() return enabled end,FindFirstChild=function() return nil end}
local info={Modifiers=mods,Wave={Value=5},Gamemode={Value='Easy'},Message={Value='GAME OVER'},DifficultyMultiplier={Value=1}}
function info:WaitForChild() return mods end
local queuedMultiplier
local hiddenStarted,hiddenWon=false,false
function info:GetAttribute(key) if key=="HiddenWaveStarted" then return hiddenStarted elseif key=="HiddenWaveWon" then return hiddenWon end;return queuedMultiplier end
local workspace={Info=info,Map={FindFirstChildOfClass=function() return {Name='Outskirts',FindFirstChild=function() return nil end} end}}
local generation=1
local Match={Capture=function() return generation end}
local data={}
local rewardLock={}
local EventWallet={Version=function() return 0 end,MarkSaved=function() end}
local TimescalePurchase={Version=function() return 0 end,MarkSaved=function() end,Publish=function() end}
local MatchRewards={ApplyXP=function(value) return value end}
local game={GetService=function() return {UserOwnsGamePassAsync=function() return false end} end}
local task={delay=function() error('five-second lock must not re-enable match rewards') end,wait=function() end}
local writes=0
local database={UpdateAsync=function(_,_,fn) writes+=1;fn() end}
local player={UserId=1,FindFirstChild=function() return {Value=0} end,Kick=function(_,reason) error(reason) end}
local function fresh(mode,wave,message,names)
 generation+=1
 enabled={}
 for _,name in names or {} do table.insert(enabled,{Name=name,Value=true,IsA=function(_,kind) return kind=='BoolValue' end}) end
 info.Gamemode.Value=mode;info.Wave.Value=wave;info.Message.Value=message
 data[1]={Coins=0,Exp=0,Gems=0,Pumpkins=0,Wins=0,Kills=0}
end
'''+s[a:b]+r'''
fresh('Easy',5,'GAME OVER',{'More Starting Cash'})
saveData(player)
assert(data[1].Coins==11 and data[1].Exp==3 and data[1].Losses==1 and data[1].Wins==0)
local saved=writes;saveData(player)
assert(writes==saved and data[1].Losses==1,'repeat save counted another loss')
fresh('Easy',5,'GAME OVER',{'More Starting Cash','Death Wish'})
saveData(player);assert(data[1].Coins==26 and data[1].Losses==1)
fresh('Easy',16,'VICTORY',{'Double HP','Last Life'})
saveData(player)
assert(data[1].Wins==1 and data[1].EasyWins==1 and data[1].Losses==0)
assert(data[1].ModifierWins['Double HP']==1 and data[1].ModifierWins['Last Life']==1)
assert(data[1].CompletedMaps.Outskirts.Easy and data[1].Pumpkins==121)
saved=writes;saveData(player);assert(writes==saved and data[1].Wins==1)
fresh('Hard',32,'VICTORY',{'More Starting Cash','Death Wish'})
saveData(player)
assert(data[1].Wins==0 and not data[1].HardWins and next(data[1].ModifierWins)==nil,'positive modifier offset restored win eligibility')
assert(data[1].CompletedMaps.Outskirts==nil,'reducing modifier awarded a completion medal')
assert(data[1].Losses==0,'a disqualified victory is not a defeat')
assert(data[1].Coins==1785 and data[1].Pumpkins==340)
fresh('Hard',20,'GAME OVER',{'Generous Farms','Extra Lives'})
saveData(player);assert(data[1].Coins==0 and data[1].Exp==0 and data[1].Pumpkins==0 and data[1].Losses==1)
fresh('Normal',10,'',{})
saveData(player);assert(data[1].Wins==0 and data[1].Losses==0,'mid-match exit is not an actual loss')
fresh('Hard',32,'VICTORY',{'Last Life'})
queuedMultiplier=1.54
saveData(player);assert(data[1].Coins==2264,'queued rewards must add map and modifier bonuses, not multiply them')
queuedMultiplier=nil
hiddenStarted=true;hiddenWon=false
fresh('Hard',33,'GAME OVER',{'Last Life'})
saveData(player)
assert(data[1].Coins==666 and data[1].Exp==133 and data[1].Gems==0 and data[1].Losses==1)
assert(data[1].HighestWaves.Outskirts==32 and data[1].Wins==0,'secret loss must record wave 32')
hiddenWon=true
fresh('Hard',33,'VICTORY',{'Last Life'})
saveData(player)
assert(data[1].Coins==1929 and data[1].Gems==316 and data[1].HardWins==1 and data[1].HighestWaves.Outskirts==33)
saved=writes;saveData(player);assert(writes==saved and data[1].Coins==1929,'secret rewards pay once')
fresh('Hard',33,'VICTORY',{'Last Life','More Starting Cash'})
saveData(player)
assert(data[1].Coins==1073 and data[1].Gems==207 and data[1].Wins==0,'reductions apply to secret bonuses too')
print('Match payouts: reductions at every stage, per-modifier wins, losses, medals, nonnegative rewards and once-per-match credit passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
