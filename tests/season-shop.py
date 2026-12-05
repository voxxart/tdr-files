"""Execute actual seasonal purchase logic, including yielding saves and retries."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
source=(root/'Tower Defense R (Lobby)/ServerScriptService/SeasonShopService.luau').read_text()
catalog=(root/'Tower Defense R (Lobby)/ReplicatedStorage/GameModules/SeasonShopData.luau').read_text()
code='local Catalog=(function()\n'+catalog+'\nend)()\nlocal Service=(function()\n'+source+'\nend)()\n'+r'''
local player={}
local profile={CandyCanes=30000,EventCurrency=900,Coins=5,Gems=2,OwnedSkins={}}
local saved,writes=nil,0
local canSave=true
local hold=false
local shop=Service.new(Catalog,function() return profile end,function()
 writes+=1
 if hold then coroutine.yield() end
 if canSave then
  saved={CandyCanes=profile.CandyCanes,Coins=profile.Coins,Gems=profile.Gems,OwnedSkins=table.clone(profile.OwnedSkins),Receipts=table.clone(profile.SeasonShopReceipts)}
  return true
 end
 return false
end)
local function buy(item,token) return shop:Buy(player,item,token) end
assert(not buy('Unknown','request1').Success)
assert(not buy('Coins','').Success and profile.CandyCanes==30000 and writes==0)
local first=buy('Festive Tree','request1')
assert(first.Success and profile.CandyCanes==27500 and #profile.OwnedSkins==1 and profile.OwnedSkins[1]=='Festive Tree')
local duplicate=buy('Festive Tree','request1')
assert(duplicate.Success and duplicate.Duplicate and profile.CandyCanes==27500 and #profile.OwnedSkins==1)
assert(not buy('Festive Tree','request2').Success and writes==1)
assert(buy('Santa Mortar','request3').Success and profile.CandyCanes==22225)
assert(buy('Festive Outlaw','request4').Success and profile.CandyCanes==14225)
assert(buy('Coins','request5').Success and profile.Coins==1005 and profile.CandyCanes==11600)
assert(buy('Coins','request5').Duplicate and profile.Coins==1005)
assert(buy('Coins','request6').Success and profile.Coins==2005 and profile.CandyCanes==8975)
assert(buy('Gems','request7').Success and profile.Gems==102 and profile.CandyCanes==7595)
assert(profile.EventCurrency==900,'shop spent the wrong currency field')
-- Save failure retains a receipt and does not grant a second time on retry.
canSave=false
local pending=buy('Gems','request8')
assert(pending.Pending and not pending.Success and profile.Gems==202 and profile.CandyCanes==6215)
assert(not buy('Coins','request9').Success)
canSave=true
assert(buy('Gems','request8').Success and profile.Gems==202 and saved.Gems==202)
-- Another request cannot enter while the first save yields.
hold=true
local co=coroutine.create(function() assert(buy('Gems','request9').Success) end)
assert(coroutine.resume(co) and coroutine.status(co)=='suspended')
assert(not buy('Gems','request0').Success and profile.Gems==302)
hold=false;assert(coroutine.resume(co) and coroutine.status(co)=='dead')
-- Stored receipt is idempotent after a new service instance/profile load.
local loaded=Service.new(Catalog,function() return profile end,function() error('duplicate must not save again') end)
assert(loaded:Buy(player,'Gems','request9').Duplicate and profile.Gems==302)
profile.CandyCanes=1379
local insufficient=buy('Gems','requestA')
assert(not insufficient.Success and profile.CandyCanes==1379 and profile.Gems==302)
assert(insufficient.Error:find('1 more CandyCanes',1,true))
assert(not buy('Coins','request9').Success,'receipt must not change item identity')
print('Season shop: exact prices/grants, one-time skins, repeatable bundles, receipt replay, save failure/retry, yielding concurrency and insufficient balance passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
