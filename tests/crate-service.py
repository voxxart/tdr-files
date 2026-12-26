"""Execute live crate persistence, receipts, policy and duplicate protection."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R (Lobby)'
paths={'profile':base/'ReplicatedStorage/GameModules/CrateProfile.luau','service':base/'ServerScriptService/CrateService.luau','catalog':base/'ReplicatedStorage/GameModules/CrateDefinitions.luau','skins':base/'ReplicatedStorage/SkinShop.luau'}
assert paths['profile'].read_bytes()==(root/'Tower Defense R/ReplicatedStorage/GameModules/CrateProfile.luau').read_bytes()
shop=(base/'ServerScriptService/ShopServer.server.luau').read_text()
receipt=shop[shop.index('local crateService='):shop.index('_G.ShopServer =')]
code='local sources={}\n'+''.join(f'sources.{key}=[====[{path.read_text()}]====]\n' for key,path in paths.items())
code+=r'''

local Profile=assert(loadstring(sources.profile))()
local Catalog=assert(loadstring(sources.catalog))()
local skinModule=assert(loadstring(sources.skins));setfenv(skinModule,setmetatable({game={ReplicatedStorage={GameModules={SeasonShopData='season'}}},require=function() return {Items={}} end},{__index=getfenv()}));local Skins=skinModule()
assert(Catalog.Hallow.ProductId==3752501192 and Catalog.Deluxe.ProductId==0)
for _,definition in Catalog do
 assert(not definition.StudioStartingAmount,'test stock leaked into live inventory')
 for _,reward in definition.Rewards do assert(Skins[reward.Tower][reward.Skin],'crate reward is not an equipable TDR skin') end
end
local env=setmetatable({warn=function() end},{__index=getfenv()})
local fn=assert(loadstring(sources.service));setfenv(fn,env);local Service=fn()
local now,roll,policyCalls=0,0,0
local allow,policyFail=true,false
local profiles,loaded={},{}
local Store={Fail=false,FailAfter=false,Conflict=nil,Writes=0}
function Store:UpdateAsync(id,mutate)
 if self.Fail then error('database offline') end
 local nextData=mutate(Profile.Copy(profiles[id]))
 if self.Conflict then
  local conflict=self.Conflict;self.Conflict=nil;conflict()
  nextData=mutate(Profile.Copy(profiles[id]))
 end
 if nextData then profiles[id]=Profile.Copy(nextData);self.Writes+=1 end
 if self.FailAfter then self.FailAfter=false;error('response lost after commit') end
 return Profile.Copy(profiles[id])
end
local p={UserId=1};loaded[1]={Coins=150,Gems=0,OwnedSkins={},CollectedBattlePassRewards2={[2]=true,[3]=true}}
local options={Catalog=Catalog,Profile=Profile,Store=Store,GetData=function(player) return loaded[player.UserId] end,
 Products={[7]={give=function(data) data.Coins+=500 end},[8]={give=function(data) data.Gems+=100 end}},
 Now=function() return now end,Roll=function() return roll end,
 GetPolicy=function() policyCalls+=1;if policyFail then error('policy down') end;return {ArePaidRandomItemsRestricted=not allow} end}
local service=Service.new(options)
local function request(action,id,token) now+=.3;return service:Request(p,action,id,token) end
local snapshot=request('Snapshot').Snapshot
assert(snapshot.Crates.Hallow.Amount==0 and not snapshot.Crates.Hallow.CanOpen and snapshot.Crates.Hallow.CanPurchase)
assert(#snapshot.Crates.Hallow.Rewards==6 and snapshot.Crates.Hallow.Rewards[1].Chance==100/6,'contents require no crate')
assert(request('Purchase','Hallow').ProductId==3752501192 and Store.Writes==0,'prompt path granted inventory')
assert(not request('Open','Hallow','opening-0000').Ok)
assert(not request('Open','Fake','opening-0001').Ok and not request('Open','Hallow',{}).Ok)
assert(not request('Give','Hallow',100).Ok)
assert(service:GrantEarned(p,'Hallow',2))
assert(profiles[1].CollectedBattlePassRewards2[1]==2 and profiles[1].CollectedBattlePassRewards2[2]==3,'new-profile serialization must normalize the legacy BP set')
assert(loaded[1].CrateInventory.Hallow.Earned==2)
local result=request('Open','Hallow','opening-0001')
assert(result.Ok and result.Reward.Skin==Catalog.Hallow.Rewards[1].Skin)
assert(loaded[1].CrateInventory.Hallow.Earned==1 and table.find(loaded[1].OwnedSkins,result.Reward.Skin))
assert(profiles[1].CrateInventory.Hallow.Earned==1 and table.find(profiles[1].OwnedSkins,result.Reward.Skin),'reward/consumption must be durable before reply')
assert(result.Snapshot.Crates.Hallow.Rewards[1].Chance==0 and result.Snapshot.Crates.Hallow.Rewards[2].Chance==20)
roll=.99
local replay=request('Open','Hallow','opening-0001')
assert(replay.Ok and replay.Duplicate and replay.Reward.Skin==result.Reward.Skin and loaded[1].CrateInventory.Hallow.Earned==1)
assert(not request('Open','Deluxe','opening-0001').Ok)
local cachedPolicyCalls=policyCalls
request('Snapshot');request('Snapshot')
assert(policyCalls==cachedPolicyCalls,'read-only snapshots should reuse the policy cache')
-- Paid stock is receipt-only and replay-safe, including ambiguous save failures.
local receipt={ProductId=3752501192,PurchaseId='purchase-0001'}
assert(service:Receipt(p,receipt));assert(service:Receipt(p,receipt))
assert(profiles[1].CrateInventory.Hallow.Paid==1)
Store.Fail=true
assert(not service:Receipt(p,{ProductId=3752501192,PurchaseId='purchase-0002'}))
assert(loaded[1].CrateInventory.Hallow.Paid==1)
Store.Fail=false;Store.FailAfter=true
assert(not service:Receipt(p,{ProductId=3752501192,PurchaseId='purchase-0002'}))
assert(profiles[1].CrateInventory.Hallow.Paid==2 and loaded[1].CrateInventory.Hallow.Paid==1)
assert(service:Receipt(p,{ProductId=3752501192,PurchaseId='purchase-0002'}))
assert(loaded[1].CrateInventory.Hallow.Paid==2 and profiles[1].CrateInventory.Hallow.Paid==2)
assert(not service:Receipt(p,{ProductId=999,PurchaseId='unknown'}))
-- Off-sale disables authorization while preserving earned openings and catalog viewing.
Catalog.Hallow.OnSale=false
local salePlayer={UserId=2};local saleData={Coins=150,Gems=0,OwnedSkins={}}
local saleOptions=table.clone(options);saleOptions.GetData=function() return saleData end
local saleService=Service.new(saleOptions)
local offSale=saleService:Handle(salePlayer,'Snapshot').Snapshot.Crates.Hallow
assert(not offSale.OnSale and not offSale.CanPurchase and #offSale.Rewards==6)
local unavailable=saleService:Handle(salePlayer,'Purchase','Hallow')
assert(not unavailable.Ok and not unavailable.ProductId,'off-sale crate returned a purchase authorization')
assert(saleService:GrantEarned(salePlayer,'Hallow',1))
assert(saleService:Handle(salePlayer,'Open','Hallow','off-sale-earned').Ok,'turning off sale blocked owned earned crates')
Catalog.Hallow.OnSale=true
local stale=Profile.Copy(loaded[1])
loaded[1].Coins=100 -- Unsaved shop spending must survive the purchase.
assert(service:Receipt(p,{ProductId=7,PurchaseId='coins-0001'}))
assert(loaded[1].Coins==600)
assert(service:Receipt(p,{ProductId=7,PurchaseId='coins-0001'}));assert(loaded[1].Coins==600)
local merged=Profile.MergeForSave(stale,profiles[1])
assert(merged.Coins==650 and merged.CrateInventory.Hallow.Paid==2,'stale save lost a paid grant')
Profile.Sync(stale,profiles[1]);Profile.Sync(stale,profiles[1]);assert(stale.Coins==650,'sync doubled a receipt grant')
-- Consumed crate, skin and open receipt are also atomic under lost responses.
Store.FailAfter=true
local lost=request('Open','Hallow','opening-lost')
assert(not lost.Ok and lost.Retry)
local paidBefore=profiles[1].CrateInventory.Hallow.Paid
local committedSkin=profiles[1].CrateOpenReceipts[#profiles[1].CrateOpenReceipts].Reward.Skin
roll=.2
local recovered=request('Open','Hallow','opening-lost')
assert(recovered.Ok and recovered.Duplicate and recovered.Reward.Skin==committedSkin)
assert(profiles[1].CrateInventory.Hallow.Paid==paidBefore)
-- Different servers competing for the same key cannot choose the same skin.
local otherLoaded=Profile.Copy(profiles[1])
local otherOptions=table.clone(options);otherOptions.GetData=function() return otherLoaded end
local other=Service.new(otherOptions)
assert(service:GrantEarned(p,'Hallow',2))
local nested
Store.Conflict=function() nested=other:Handle(p,'Open','Hallow','opening-other') end
local concurrent=request('Open','Hallow','opening-current')
assert(concurrent.Ok and nested.Ok and concurrent.Reward.Skin~=nested.Reward.Skin)
local seen={};for _,skin in profiles[1].OwnedSkins do assert(not seen[skin],'duplicate owned skin');seen[skin]=true end
-- A stale game-place save preserves the latest transaction ledger and ownership.
local gameData=Profile.Copy(merged);gameData.Gems+=300;gameData.Coins-=20
local saved=Profile.MergeForSave(gameData,profiles[1])
assert(saved.Gems==300 and saved.Coins==630)
assert(saved.CrateVersion==profiles[1].CrateVersion and #saved.CrateOpenReceipts==#profiles[1].CrateOpenReceipts)
for _,skin in profiles[1].OwnedSkins do assert(table.find(saved.OwnedSkins,skin)) end
-- Paid random policy: browsing is allowed, earned stock opens, paid stock does not.
allow=false -- A cached allow must not authorize a newly restricted purchase/open.
local denied=request('Purchase','Hallow',{PaidAllowed=true})
assert(not denied.Ok and denied.Restricted and denied.ProductId==nil and denied.Snapshot.PaidAllowed==false,'purchase trusted a cached/client policy value')
local restricted=request('Snapshot').Snapshot
assert(#restricted.Crates.Hallow.Rewards==6 and not restricted.Crates.Hallow.CanPurchase)
local stockBefore=Profile.Copy(profiles[1].CrateInventory.Hallow)
local writesBefore=Store.Writes
allow=true;assert(service:PaidAllowed(p,true));allow=false
assert(not service:Receipt(p,{ProductId=3752501192,PurchaseId='restricted-direct-prompt'}),'direct product prompt bypassed the receipt policy gate')
assert(profiles[1].CrateInventory.Hallow.Paid==stockBefore.Paid and not profiles[1].DeveloperProductReceipts['restricted-direct-prompt'] and Store.Writes==writesBefore)
assert(service:Receipt(p,receipt),'a previously fulfilled receipt must still acknowledge safely under restriction')
assert(profiles[1].CrateInventory.Hallow.Paid==stockBefore.Paid,'duplicate restricted receipt granted new paid stock')
assert(request('Open','Hallow','opening-0001').Duplicate,'recovery of an already-saved opening must not grant or consume again')
assert(service:GrantEarned(p,'Deluxe',1))
assert(request('Open','Deluxe','earned-policy').Ok)
loaded[1].CrateInventory.Deluxe={Earned=0,Paid=1};profiles[1].CrateInventory.Deluxe={Earned=0,Paid=1}
allow=true;assert(service:PaidAllowed(p,true));allow=false
assert(not request('Open','Deluxe','paid-policy').Ok,'paid opening trusted a cached allow after policy changed')
policyFail=true
local policyDenied=request('Purchase','Deluxe')
assert(not policyDenied.Ok and policyDenied.Restricted and not policyDenied.Snapshot.PaidAllowed,'failed policy lookup did not fail closed')
assert(not service:Receipt(p,{ProductId=3752501192,PurchaseId='policy-failed-receipt'}))
local policyCallsBeforeCurrency=policyCalls
assert(service:Receipt(p,{ProductId=8,PurchaseId='currency-still-allowed'}),'non-random currency product was blocked')
assert(policyCalls==policyCallsBeforeCurrency)
assert(not request('Snapshot').Snapshot.PaidAllowed)
local originalGetPolicy=options.GetPolicy
options.GetPolicy=function() return {} end
assert(not request('Purchase','Hallow').Ok,'missing policy field authorized a purchase')
options.GetPolicy=originalGetPolicy
policyFail=false;allow=true;now+=301
assert(request('Snapshot').Snapshot.PaidAllowed)
-- Finished collections consume nothing and cannot be purchased, even with stock.
for _,reward in Catalog.Hallow.Rewards do Profile.UnionSkins(profiles[1],{reward.Skin});Profile.UnionSkins(loaded[1],{reward.Skin}) end
local before=Profile.Copy(profiles[1].CrateInventory.Hallow)
assert(not request('Open','Hallow','completed-open').Ok)
assert(profiles[1].CrateInventory.Hallow.Earned==before.Earned and profiles[1].CrateInventory.Hallow.Paid==before.Paid)
local complete=request('Snapshot').Snapshot.Crates.Hallow
assert(complete.Remaining==0 and not complete.CanPurchase and not complete.CanOpen)
service.Busy[p]=true;assert(not request('Snapshot').Ok);service.Busy[p]=nil
assert(request('Snapshot').Ok);assert(not service:Request(p,'Snapshot').Ok,'request rate limit missing')
loaded[1]=nil;assert(not request('Open','Hallow','not-loaded').Ok)
-- Exercise the real single ProcessReceipt callback, including retry decisions.
loaded[1]=Profile.Copy(profiles[1])
local MarketplaceService={}
local Players={GetPlayerByUserId=function(_,id) return if id==1 then p else nil end}
local data=loaded;local database=Store;local PRODUCTS=options.Products
local messages=0
local ReplicatedStorage={Messages={FireClient=function() messages+=1 end}}
local Enum={ProductPurchaseDecision={PurchaseGranted='Granted',NotProcessedYet='Retry'}}
local script={Parent={CrateService='service'}}
local require=function(name) assert(name=='service');return {Start=function(getData,store,products,parent) assert(store==Store and products==PRODUCTS and getData(p)==loaded[1]);return service end} end
''' +receipt+r'''
local process=MarketplaceService.ProcessReceipt
assert(process({PlayerId=2,ProductId=3752501192,PurchaseId='absent'})=='Retry')
assert(process({PlayerId=1,ProductId=999,PurchaseId='unknown'})=='Retry')
Store.Fail=true
assert(process({PlayerId=1,ProductId=3752501192,PurchaseId='callback-receipt'})=='Retry')
Store.Fail=false
assert(process({PlayerId=1,ProductId=3752501192,PurchaseId='callback-receipt'})=='Granted')
assert(process({PlayerId=1,ProductId=3752501192,PurchaseId='callback-receipt'})=='Granted' and messages==1)
print('Crates passed: catalog skins, odds, no free stock, policy, atomic grants, receipt/token retries, concurrent rolls, stale-place saves and existing currency products')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'crate-service.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
