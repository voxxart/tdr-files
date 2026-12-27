"""Actual wallet -> saved profile -> Lobby BP conversion/HUD/save round trip."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R (Lobby)/ServerScriptService/ShopServer.server.luau').read_text()
publish=s[s.index('local function publishEventCurrency('):s.index('local QuestCatalogs=')]
bp=s[s.index('\tlocal function BPlevelUp()'):s.index('\n\tlevelUp()',s.index('\tlocal function BPlevelUp()'))]
save=s[s.index('local function SaveData('):s.index('-- Reaper\'s client contract',s.index('local function SaveData('))]
wallet=(root/'Tower Defense R/ServerScriptService/EventCurrencySystem/Wallet.luau').read_text().replace('local Config=require(game.ReplicatedStorage.GameModules.EventCurrencyConfig)','local Config=EventCurrencyConfig')
profile=(root/'Tower Defense R/ReplicatedStorage/GameModules/CrateProfile.luau').read_text()
code='local CrateProfile=(function()\n'+profile+'\nend)()\n'+r'''
local EventCurrencyConfig={CurrencyKey='EventCurrency'}
local SeasonShopCatalog={}
local player={UserId=1,Name='Test',Attributes={}}
function player:SetAttribute(key,value) self.Attributes[key]=value end
local playerData={Coins=0,Gems=0,EventCurrency=10,Pumpkins=250,HalloweenBPLevel1=0,RequiredPumpkins=100}
local data={[1]=playerData}
local Wallet=(function()
'''+wallet+r'''
end)()
Wallet.Bind(function(p) return data[p.UserId] end)
assert(Wallet.Credit(player,145) and data[1].EventCurrency==155,'pickups must modify playerData, not just attributes')
local stored
local writes=0
local database={UpdateAsync=function(_,id,callback) writes+=1;stored=callback(stored) end}
local task={wait=function() end}
local function bpSetToArray(set) return {} end
'''+publish+save+r'''
assert(SaveData(player)==true and stored.EventCurrency==155)
-- New Lobby process loads that same bank into its loaded profile.
playerData=table.clone(stored);data[1]=playerData
local levels=0
local ReplicatedStorage={BPLevelUp={FireClient=function() levels+=1;assert(levels<20,'BP loop consumed the wrong field') end}}
local function calculateRequiredBPExp() return 100 end
local function grantUnclaimedBPRewardsUpTo() end
'''+bp+r'''
BPlevelUp()
assert(playerData.Pumpkins==50 and playerData.HalloweenBPLevel1==2)
assert(playerData.EventCurrency==155,'BP progression spent unrelated event currency')
publishEventCurrency(player,playerData)
assert(player.Attributes.EventCurrencyBalance==155 and player.Attributes.EventCurrencyKey=='EventCurrency')
assert(SaveData(player)==true and stored.EventCurrency==155 and stored.Pumpkins==50)
EventCurrencyConfig.CurrencyKey='CandyCanes';playerData.CandyCanes=73
publishEventCurrency(player,playerData)
assert(player.Attributes.EventCurrencyBalance==73 and player.Attributes.EventCurrencyKey=='CandyCanes')
assert(Wallet.Credit(player,4) and playerData.CandyCanes==77 and playerData.EventCurrency==155)
assert(SaveData(player)==true and stored.CandyCanes==77)
-- Seasonal shop and Lobby HUD select CandyCanes even with an older drop config.
EventCurrencyConfig.CurrencyKey='EventCurrency';SeasonShopCatalog.CurrencyKey='CandyCanes'
publishEventCurrency(player,playerData)
assert(player.Attributes.EventCurrencyKey=='CandyCanes' and player.Attributes.EventCurrencyBalance==77)
print('Event currency round trip: wallet credits loaded data, saves/reloads, BP spends Pumpkins, Lobby publishes saved configured balance passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
