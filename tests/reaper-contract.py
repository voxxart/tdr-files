"""Actual Reaper definition/service plus shop, reward-event and contract-card integration."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R (Lobby)'
shop=(base/'ServerScriptService/ShopServer.server.luau').read_text()
client=(base/'StarterGui/ShopSystem.client.luau').read_text()
paths={'definition':base/'ReplicatedStorage/GameModules/ReaperContract.luau','service':base/'ServerScriptService/ReaperContractService.luau','award':base/'ServerScriptService/AwardReward.server.luau','fixture':root/'tests/fixtures/settings-engine.luau'}
sources={k:p.read_text() for k,p in paths.items()}
sources['purchase']=shop[shop.index('local CONTRACT_PRICES ='):shop.index('-- Standard achievements are now')]
sources['interact']=shop[shop.index('ReplicatedStorage.InteractItem.OnServerInvoke ='):shop.index('ReplicatedStorage.InteractSkin.OnServerInvoke =')]
sources['cards']=client[client.index('local function objective(key, goal)'):client.index('local function bindContractCards()')]
code='local sources={}\n'+''.join(f'sources.{key}=[====[{value}]====]\n' for key,value in sources.items())
code+=r'''
local Definition=assert(loadstring(sources.definition))()
local Service=assert(loadstring(sources.service))()
local fixture=assert(loadstring(sources.fixture))();local node=fixture.Node
local player=node('Player','Tester');player.UserId=1
local now=0;local data={};local saved;local writes,notifications,publishes,badgeCalls=0,0,0,0
local fails,badge,errorBadge=false,false,false
local function copy(t) if type(t)~='table' then return t end;local n={};for k,v in t do n[k]=copy(v) end;return n end
local function fresh(gems)
 data[1]={Gems=gems or 10000,Coins=10000000000,OwnedTowers={},SelectedTowers={},OwnedSkins={},OwnedTagFlairs={},UnlockedQuests={},Kills=0,HardWins=0,EasyWins=1000,QuestStats={EasyDeathWish=0}}
end
local options={Definition=Definition,GetData=function(p) return data[p.UserId] end,Now=function() return now end,
 SaveData=function() writes+=1;if fails then return false end;saved=copy(data[1]);return true end,
 HasBadge=function(_,id) badgeCalls+=1;assert(table.find(Definition.LegacyBadges,id));if errorBadge then error('lookup failed') end;return badge end,
 Publish=function() publishes+=1 end,Notify=function() notifications+=1 end}
local service=Service.new(options)
local function claim() now+=1;return service:Claim(player) end
assert(Definition.Price==6500 and Definition.Currency=='Gems' and Definition.Requirements[1].Goal==3500000 and Definition.Requirements[2].Goal==50 and Definition.Requirements[3].Stat=='QuestStats.EasyDeathWish')
assert(not service:Purchase(player))
fresh(6499);assert(not service:Purchase(player) and data[1].Gems==6499 and #data[1].UnlockedQuests==0)
fresh(6500);assert(service:Purchase(player) and data[1].Gems==0 and data[1].UnlockedQuests[1]=='Reaper' and #data[1].OwnedTowers==0)
assert(service:Purchase(player) and data[1].Gems==0 and #data[1].UnlockedQuests==1,'repeated purchase charged again')
data[1].Kills=3499999;data[1].HardWins=50;data[1].QuestStats.EasyDeathWish=1;assert(not claim())
data[1].Kills=3500000;data[1].HardWins=49;assert(not claim())
data[1].HardWins=50;data[1].QuestStats.EasyDeathWish=0;assert(not claim(),'ordinary Easy wins satisfied Death Wish')
data[1].QuestStats.EasyDeathWish=1;assert(claim() and data[1].OwnedTowers[1]=='Reaper' and saved.OwnedTowers[1]=='Reaper')
local notified=notifications;assert(claim() and #data[1].OwnedTowers==1 and notifications==notified)
fresh();data[1].Kills=3500000;data[1].HardWins=50;data[1].QuestStats.EasyDeathWish=1
assert(not claim(),'complete stats bypassed the gem unlock')
fresh(6500);data[1].OwnedTowers={'Reaper'}
local before=writes;assert(service:Purchase(player) and claim() and data[1].Gems==6500 and writes==before and #data[1].UnlockedQuests==0,'existing owner paid or needed requirements again')
-- Saving failures keep one in-memory debit/grant and retry without duplicating either.
fresh();fails=true
assert(not service:Purchase(player) and data[1].Gems==3500 and service.Pending[player]=='Purchase')
assert(not service:Purchase(player) and data[1].Gems==3500 and #data[1].UnlockedQuests==1)
fails=false;assert(service:Purchase(player) and data[1].Gems==3500 and service.Pending[player]==nil)
data[1].Kills=3500000;data[1].HardWins=50;data[1].QuestStats.EasyDeathWish=1
fails=true;notified=notifications;assert(not claim() and #data[1].OwnedTowers==1 and notifications==notified)
fails=false;assert(claim() and #data[1].OwnedTowers==1 and saved.OwnedTowers[1]=='Reaper' and notifications==notified+1)
-- Reentrant requests during a yielding save cannot spend or grant twice.
fresh();local save=options.SaveData
options.SaveData=function(p) assert(not service:Purchase(p) and not service:Claim(p));return save(p) end
assert(service:Purchase(player) and data[1].Gems==3500 and #data[1].UnlockedQuests==1)
options.SaveData=save
-- Legacy Halloween ownership remains a server-verified earned route.
fresh();service:Forget(player);badge=true;assert(claim() and data[1].Gems==10000 and #data[1].OwnedTowers==1)
fresh();service:Forget(player);badge=false;errorBadge=true;assert(not claim() and #data[1].OwnedTowers==0)
errorBadge=false;service:Forget(player)
-- Real PurchaseQuest and AwardReward handlers route Reaper through this service.
local rep=node('Folder','Rep');local events=node('Folder','Events',rep);local update=node('RemoteEvent','UpdateDataUI',events);function update:FireClient() end
for _,name in {'PurchaseQuest','GetData','InteractItem'} do node('RemoteFunction',name,rep) end
for _,name in {'NotifcationSend','Messages','GuiInteracted'} do local e=node('RemoteEvent',name,rep);function e:FireClient() end end
node('Folder','Towers',rep)
local reward=node('RemoteEvent','AwardReward',rep);reward.OnServerEvent=fixture.Signal()
local active=Service.Bind(options)
local env=setmetatable({ReplicatedStorage=rep,ReaperContracts=Service,data=data,SaveData=options.SaveData,
 game={GetService=function() return rep end},script={Parent={ReaperContractService='service'}},require=function(id) assert(id=='service');return Service end,
 _G={ShopServer={GetPlayerData=options.GetData}},warn=function() end},{__index=getfenv()})
local fn=assert(loadstring(sources.purchase));setfenv(fn,env);fn()
fresh(6500)
assert(rep.PurchaseQuest.OnServerInvoke(player,'Reaper',0,'Coins') and data[1].Gems==0 and data[1].Coins==10000000000)
fn=assert(loadstring(sources.award));setfenv(fn,env);fn()
now+=1;reward.OnServerEvent:Fire(player,'Tower','Reaper');assert(#data[1].OwnedTowers==0,'forged reward event ignored requirements')
now+=1;reward.OnServerEvent:Fire(player,'Skin','Reaper');assert(#data[1].OwnedSkins==0)
data[1].Kills=3500000;data[1].HardWins=50;data[1].QuestStats.EasyDeathWish=1
now+=1;reward.OnServerEvent:Fire(player,'Tower','Reaper');assert(#data[1].OwnedTowers==1)
-- The ordinary tower-shop endpoint cannot buy Reaper directly, even with huge balances.
env.towers={Reaper={Name='Reaper',Price=1,GemTower=true}}
env.getItemStatus=function(p) return if Definition.Owned(data[p.UserId]) then 'Owned' else 'Sale' end
env.MAX_SELECTED_TOWERS=6
fn=assert(loadstring(sources.interact));setfenv(fn,env);fn()
fresh(10000000000);rep.InteractItem.OnServerInvoke(player,'Reaper');assert(#data[1].OwnedTowers==0 and data[1].Gems==10000000000)
data[1].OwnedTowers={'Reaper'};rep.InteractItem.OnServerInvoke(player,'Reaper');assert(data[1].SelectedTowers[1]=='Reaper','existing owners lost normal equip')
-- Execute the actual shared client contract definitions, progress/card and click guards.
local ContractScroll=node('ScrollingFrame','ScrollingFrame')
local card=node('Frame','Reaper',ContractScroll);node('Frame','Completed',card)
local scroll=node('ScrollingFrame','ScrollingFrame',node('Frame','Quests',card))
for _,name in {'One','Two','Three'} do
 local row=node('Frame',name,scroll);node('TextLabel','Quest1',row).Text='Old copied objective'
 local progress=node('Frame','Progress',row);node('Frame','Bar',progress);node('TextLabel','Exp',progress);node('TextLabel','Exp1',progress)
end
local buttons=node('Frame','Buttons',card)
for _,name in {'Purchase','Claim'} do
 local holder=node('Frame',name,buttons);node('ImageButton','Button',holder);node('TextLabel','Value',holder).Text='6500'
end
local function image(name,parent)
 local n=node('ImageLabel',name,parent);local basic=n.IsA;rawset(n,'IsA',function(self,k) return k=='GuiObject' or basic(self,k) end);return n
end
image('Icon',buttons.Purchase);image('Owned',buttons.Purchase)
local clientEnv=setmetatable({ReaperContract=Definition,ContractScroll=ContractScroll,playerData={},
 _contractClaiming={},_contractBaseText={},_contractBaseColors={},_contractBadgeCache={},_contractConnections={},
 Color3={new=function(...) return {...} end,fromRGB=function(...) return {...} end},UDim2={new=fixture.Dim},
 Comma=function(n) local s=tostring(n);while true do local next,n=s:gsub('^(-?%d+)(%d%d%d)','%1,%2');s=next;if n==0 then return s end end end,
 refreshTopBars=function() end,refreshAllNametagCards=function() end,playClick=function() end,
 ReplicatedStorage=rep,task={delay=function() end},ContractReward=reward},{__index=getfenv()})
local extra=sources.cards..'\nreturn {Config=CONTRACTS.Reaper,Update=updateContractCard,Buy=buyContract,Claim=claimContract,Progress=getObjectiveProgress}'
fn=assert(loadstring(extra));setfenv(fn,clientEnv);local cards=fn()
clientEnv.playerData={Gems=6500,OwnedTowers={},UnlockedQuests={},Kills=3500000,HardWins=50,EasyWins=9999,QuestStats={EasyDeathWish=0}}
cards.Update(card,cards.Config)
assert(buttons.Purchase.Value.Text=='6,500' and buttons.Purchase.Button.Interactable and not buttons.Claim.Button.Interactable)
assert(scroll.One.Quest1.Text:find('3,500,000',1,true) and scroll.Two.Quest1.Text:find('Hard Mode 50',1,true) and scroll.Three.Quest1.Text:find('Death Wish',1,true))
assert(scroll.Three.Progress.Exp.Text=='0' and scroll.Three.Progress.Exp1.Text=='1','third row used EasyWins instead of modifier wins')
clientEnv.playerData.UnlockedQuests={'Reaper'};clientEnv.playerData.QuestStats.EasyDeathWish=1
cards.Update(card,cards.Config);assert(buttons.Claim.Button.Interactable and not buttons.Purchase.Button.Interactable)
clientEnv.playerData={OwnedTowers={'Reaper'},UnlockedQuests={},Kills=0,HardWins=0,QuestStats={}}
cards.Update(card,cards.Config)
assert(card.Completed.Visible and not buttons.Claim.Button.Interactable and not buttons.Purchase.Button.Interactable and buttons.Purchase.Value.Text=='Owned')
for _,row in scroll:GetChildren() do assert(row.Progress.Bar.Size.X.Scale==1 and row.Quest1.Text:find('[QUEST COMPLETE]',1,true)) end
local sent=0;rawset(rep.PurchaseQuest,'InvokeServer',function() sent+=1 end)
cards.Buy(cards.Config);assert(sent==0,'owned contract still sent a purchase request')
active:Forget(player);assert(not active.Busy[player] and not active.Pending[player] and not active.Badges[player] and not active.LastClaim[player])
print('Reaper contract passed: 6500-gem unlock, exact lifetime requirements, existing-owner completion, claim/purchase retry protection, direct-event/shop bypass checks, legacy badges, card progress and owned interaction guards')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'reaper-contract.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
