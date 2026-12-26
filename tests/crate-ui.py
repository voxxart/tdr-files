"""Run the Inventory LocalScript and real opening/preview modules with engine boundaries."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R (Lobby)'
paths={'engine':root/'tests/fixtures/settings-engine.luau','geometry':root/'tests/fixtures/projectile-engine.luau','client':base/'StarterGui/MainGUI (THIS IS A SCREENGUI)/CrateInventory.client.luau','opening':base/'ReplicatedStorage/GameModules/CrateOpening.luau','preview':base/'ReplicatedStorage/GameModules/CratePreview.luau','catalog':base/'ReplicatedStorage/GameModules/CrateDefinitions.luau','profile':base/'ReplicatedStorage/GameModules/CrateProfile.luau','service':base/'ServerScriptService/CrateService.luau','icons':base/'ReplicatedStorage/GameModules/TowerIcons.luau'}
shop=(base/'StarterGui/ShopSystem.client.luau').read_text()
skin_grid=shop[shop.index('local function skinGridComplete('):shop.index('-- Tower grid equipped indicator.') ]
sections=shop[shop.index('local function showShopSection('):shop.index('local function refreshShopDataAsync(')]
toggle=shop[shop.index('local function toggleShop('):shop.index('UIS.InputBegan:Connect(')]
code='local sources={}\n'+''.join(f'sources.{key}=[====[{path.read_text()}]====]\n' for key,path in paths.items())
code+=r'''
local engine=assert(loadstring(sources.engine))();local geometry=assert(loadstring(sources.geometry))()(engine)
local V,C=geometry.Vector3,geometry.CFrame
local function cf(x,y,z)
 local f=C.new(x,y,z)
 f.Lerp=function(a,b,t) return C.new(a.Position+(b.Position-a.Position)*t) end
 return f
end
local now=0;local tracks,jobs,logs={},{},{}
local node
local function configure(n)
 if n.Class=='ImageLabel' then
  local basic=n.IsA;rawset(n,'IsA',function(self,k) return k=='GuiObject' or basic(self,k) end)
 elseif n.Class=='Model' then
  rawset(n,'GetBoundingBox',function(self) return self:GetPivot()*C.new(self.BoundsOffset or V.zero),V.new(2,4,2) end)
 elseif n.Class=='Animator' then
  rawset(n,'LoadAnimation',function(_,animation)
   local tr=node('AnimationTrack',animation.Name);tr.Length=if animation.Name=='Intro' then 1 else 2
   tr.Stopped=engine.Signal();tr.Markers={};tr.Speed=1
   rawset(tr,'GetMarkerReachedSignal',function(self,name) self.Markers[name]=self.Markers[name] or engine.Signal();return self.Markers[name] end)
   rawset(tr,'AdjustSpeed',function(self,value) self.Speed=value end)
   rawset(tr,'Stop',function(self) local active=self.IsPlaying;self.IsPlaying=false;if active then self.Stopped:Fire() end end)
   table.insert(tracks,tr);return tr
  end)
 end
 for _,child in n:GetChildren() do configure(child) end
 return n
end
node=function(class,name,parent)
 local n=geometry.Node(class,name)
 n.MouseEnter=engine.Signal();n.MouseLeave=engine.Signal()
 local clone=n.Clone
 rawset(n,'Clone',function(self) return configure(clone(self)) end)
 configure(n)
 if parent then n.Parent=parent end
 return n
end
local native={}
local function spawn(fn,...)
 local args=table.pack(...);local thread=coroutine.create(function() fn(table.unpack(args,1,args.n)) end)
 local ok,delay=coroutine.resume(thread);assert(ok,delay)
 if coroutine.status(thread)~='dead' then table.insert(jobs,{Thread=thread,At=now+(delay or 0)}) end
 return thread
end
native.spawn=spawn
native.wait=function(dt) return coroutine.yield(dt or 0) end
native.delay=function(dt,fn) table.insert(jobs,{Thread=coroutine.create(fn),At=now+dt}) end
local renderStep=engine.Signal()
local function step(dt)
 now+=dt
 for _,tr in table.clone(tracks) do
  if tr.IsPlaying then tr.TimePosition+=dt*tr.Speed
   if tr.TimePosition>=tr.Length then if tr.Looped then tr.TimePosition%=tr.Length else tr:Stop() end end
  end
 end
 for i=#jobs,1,-1 do
  local job=jobs[i]
  if job.At<=now then
   table.remove(jobs,i);local ok,delay=coroutine.resume(job.Thread);assert(ok,delay)
   if coroutine.status(job.Thread)~='dead' then job.At=now+(delay or 0);table.insert(jobs,job) end
  end
 end
 renderStep:Fire()
end
local function advance(dt) for _=1,math.ceil(dt/.05) do step(.05) end end
local function press(control) step(.3);control.Activated:Fire() end
local world=node('Workspace','Workspace');local camera=node('Camera','Camera',world)
camera.CFrame=cf(0,0,20);camera.FieldOfView=70;camera.CameraType='Custom';world.CurrentCamera=camera
local area=node('Folder','CrateOpeningArea',world);local cratePos=node('Part','CratePos',area);cratePos.CFrame=cf(10,0,0)
local cameraPos=node('Part','CameraPos',area);cameraPos.CFrame=cf(10,2,12)
local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep)
for name,id in {CrateDefinitions='catalog',TowerIcons='icons',CratePreview='preview',CrateOpening='opening'} do local n=node('ModuleScript',name,gm);n.Id=id end
local crates=node('Folder','Crates',rep)
for _,id in {'Hallow','Deluxe'} do
 local model=node('Model',id,crates);local body=node('Folder','Crate',model);local box=node('Folder','Mainbox',body);local main=node('Part','Main',box);model.PrimaryPart=main
 local start=node('Attachment','SkinSpawn',main);start.WorldCFrame=cf(10,1,0)*C.Angles(0,math.rad(30),0)
 local display=node('Attachment','SkinDisplay',main);display.WorldCFrame=cf(10,5,0)*C.Angles(0,math.rad(90),0)
 local controller=node('AnimationController','AnimationController',model);node('Animator','Animator',controller)
 local animations=node('Folder','Animations',model);node('Animation','Intro',animations);node('Animation','Open',animations)
 local sounds=node('Folder','Sounds',model);node('Sound','Whoosh',sounds)
end
local repo=node('Folder','TowerViewport',rep)
local catalog=assert(loadstring(sources.catalog))()
for _,definition in catalog do for _,reward in definition.Rewards do
 local folder=repo:FindFirstChild(reward.Tower) or node('Folder',reward.Tower,repo)
 local model=node('Model',reward.Skin,folder);model.PrimaryPart=node('Part','HumanoidRootPart',model);model.BoundsOffset=V.new(4,0,0)
 node('Script','UntrustedSourceScript',model)
 local animations=node('Folder','Animations',model);node('Animation','Idle',animations)
 local controller=node('AnimationController','AnimationController',model);node('Animator','Animator',controller)
end end
local players=node('Folder','Players');local player=node('Player','Player',players);player.UserId=1;players.LocalPlayer=player;player.CharacterRemoving=engine.Signal();player.HasRobloxSubscription=false
local playerGui=node('PlayerGui','PlayerGui',player);local gui=node('ScreenGui','MainGUI',playerGui)
local claimGui=node('ScreenGui','GameGUI',playerGui);local claim=node('Frame','ClaimReward',claimGui)
local claimButton=node('ImageButton','Button',node('Frame','Claim',claim))
local skinPreview=node('Frame','SkinPreview',claim)
local claimViewport=node('ViewportFrame','ViewportFrame',skinPreview)
local skinName=node('TextLabel','SkinName',skinPreview);skinName.Visible=false
local legacyName=node('TextLabel','SkinName',claim);legacyName.Text='Legacy label'
local shop=node('Frame','Shop',gui);local inventory=node('Frame','Inventory',shop)
local itemArea=node('Frame','ItemArea',inventory);local itemScroll=node('ScrollingFrame','ScrollingFrame',itemArea)
local crateArea=node('Frame','Crates',itemScroll);local gadgets=node('Frame','Gadgets',itemScroll)
local template=node('ImageButton','Template',itemScroll);node('ImageLabel','Icon',template);node('TextLabel','TowerName',template);node('TextLabel','Amount',template);node('UIScale','UIScale',template)
local authoredStroke=node('UIStroke','UIStroke',template);authoredStroke.Thickness=3
node('UIGradient','Default',authoredStroke).Enabled=true;node('UIGradient','Selected',authoredStroke).Enabled=false
local detail=node('Frame','Template',inventory);local buy=node('Frame','Buy',detail);local buttons=node('Frame','Buttons',buy);node('TextLabel','Description',buy)
local purchase=node('Frame','Purchase',buttons);node('ImageButton','Button',purchase);node('TextLabel','PurchaseText',purchase);node('TextLabel','OwnedText',purchase);node('ImageLabel','PurchaseIcon',purchase);node('TextLabel','RestrictedLabel',purchase).Text='Restricted';node('ImageLabel','RestrictedIcon',purchase)
local view=node('Frame','View',buttons);node('ImageButton','Button',view);node('TextLabel','ViewText',view)
local vp=node('Frame','Viewport',detail);node('TextLabel','Main',node('Frame','Name',vp));node('ImageLabel','Icon',vp)
local skinArea=node('Frame','SkinArea',inventory);local skinScroll=node('ScrollingFrame','ScrollingFrame',skinArea)
local skinTemplate=node('ImageButton','Template',skinScroll);node('ImageLabel','Icon',skinTemplate);node('TextLabel','TowerName',skinTemplate);node('TextLabel','Chance',skinTemplate)
local script=node('LocalScript','CrateInventory',gui)
rawset(script,'FindFirstAncestorWhichIsA',function() return gui end)
local remotes=node('Folder','CrateRemotes',rep);local request=node('RemoteFunction','Request',remotes);local updated=node('RemoteEvent','Updated',remotes);updated.OnClientEvent=engine.Signal()
local refresh=node('RemoteEvent','Refresh',rep);refresh.OnClientEvent=engine.Signal()
local market={PromptProductPurchaseFinished=engine.Signal(),Prompts={},PriceCalls=0,FullPrice=250,PlusPrice=173,PriceDelay=0}
function market:GetProductInfoAsync(productId,infoType)
 assert(productId==3752501192 and infoType=='Product','price lookup must use the configured developer product')
 self.PriceCalls+=1
 local response={PriceInRobux=if player.HasRobloxSubscription then self.PlusPrice else self.FullPrice,UserBasePriceInRobux=99999,PriceDiscountDetails={}}
 local fails=self.PriceFailure
 if self.PriceDelay>0 then native.wait(self.PriceDelay) end
 if fails then error('product info unavailable') end
 return response
end
function market:PromptProductPurchase(p,id) table.insert(self.Prompts,id) end
local tweens={}
local tweenService={Create=function(_,object,info,goals)
 local t={Object=object,Goals=goals,Info=info,Cancelled=false}
 function t:Play() for key,value in self.Goals do self.Object[key]=value end end
 function t:Cancel() self.Cancelled=true end
 table.insert(tweens,t);return t
end}
local id=0
local game={GetService=function(_,name)
 return ({Players=players,ReplicatedStorage=rep,MarketplaceService=market,TweenService=tweenService,RunService={RenderStepped=renderStep},HttpService={GenerateGUID=function() id+=1;return 'open-token-'..id end}})[name]
end}
local env=setmetatable({game=game,workspace=world,script={Parent={CratePreview='preview'}},task=native,os={clock=function() return now end},
 CFrame=C,Vector3=V,Instance={new=function(class) return node(class,class) end},
 TweenInfo={new=function(...) return table.pack(...) end},Color3={new=function(...) return table.pack(...) end},Enum={InfoType={Product='Product'},EasingStyle={Sine='Sine',Quad='Quad',Quart='Quart'},EasingDirection={InOut='InOut',Out='Out'},CameraType={Scriptable='Scriptable'}},
 warn=function(message) table.insert(logs,message) end},{__index=getfenv()})
local loaded={}
local function load(key)
 if type(key)=='table' then key=key.Id end
 if loaded[key] then return loaded[key] end
 local previous=env.script;env.script={Parent=gm}
 local fn=assert(loadstring(sources[key],key));setfenv(fn,env);loaded[key]=fn();env.script=previous;return loaded[key]
end
env.require=load
local Profile=load('profile');local data={Coins=150,Gems=0,OwnedSkins={}};local stored
local store={UpdateAsync=function(_,_,fn) stored=fn(Profile.Copy(stored)) or stored;return Profile.Copy(stored) end}
local policyRestricted=false
local service=load('service').new({Catalog=catalog,Profile=Profile,Store=store,GetData=function() return data end,Products={},Now=function() return now end,Roll=function() return 0 end,
 GetPolicy=function() return {ArePaidRandomItemsRestricted=policyRestricted} end,Publish=function() updated.OnClientEvent:Fire(service:Snapshot(data,true)) end})
-- Luau's initializer scope does not expose service to its own closure.
service.Options.Publish=function() updated.OnClientEvent:Fire(service:Snapshot(data,not policyRestricted)) end
local loseResponse=false;local tokens={}
function request:InvokeServer(action,crate,token)
 if action=='Open' then table.insert(tokens,token) end
 local response=service:Request(player,action,crate,token)
 if loseResponse and action=='Open' then loseResponse=false;error('lost response') end
 return response
end
env.script=script
local client=assert(loadstring(sources.client,'CrateInventory'));setfenv(client,env);client()
assert(#crateArea:GetChildren()==2 and #gadgets:GetChildren()==0 and not template.Visible and not detail.Visible)
local hallow=crateArea.Hallow;assert(hallow.Amount.Text=='0' and hallow.TowerName.Text=='Hallow')
local deluxe=crateArea.Deluxe
for _,tile in {hallow,deluxe} do
 local strokes=0;for _,child in tile:GetChildren() do if child:IsA('UIStroke') then strokes+=1 end end
 assert(strokes==1 and not tile:FindFirstChild('CrateSelectionStroke'),'selection added an extra stroke')
 assert(tile.UIStroke.Default.Enabled and not tile.UIStroke.Selected.Enabled and tile.UIStroke.Thickness==3)
end
press(hallow)
assert(hallow.UIStroke.Selected.Enabled and not hallow.UIStroke.Default.Enabled)
press(deluxe)
assert(deluxe.UIStroke.Selected.Enabled and not deluxe.UIStroke.Default.Enabled and hallow.UIStroke.Default.Enabled and not hallow.UIStroke.Selected.Enabled)
assert(market.PriceCalls==1,'unconfigured Deluxe product should not fetch a price')
press(hallow)
local active=inventory.CrateDetails;assert(active and active.Viewport:FindFirstChild('Name').Main.Text=='Hallow')
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='250' and market.PriceCalls==1,'catalog price was not loaded or cached')
player.HasRobloxSubscription=true
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='173' and market.PriceCalls==2,'Plus must display the returned final price, not a fixed percentage or base price')
player.HasRobloxSubscription=false
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='250' and market.PriceCalls==3)
updated.OnClientEvent:Fire(service:Snapshot(data,true));hallow.MouseEnter:Fire();hallow.MouseLeave:Fire()
assert(market.PriceCalls==3 and hallow.UIStroke.Selected.Enabled and not hallow.UIStroke.Default.Enabled,'refresh/hover lost selection or refetched cached pricing')
market.PriceFailure=true;player.HasRobloxSubscription=true
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='Price unavailable' and active.Buy.Buttons.Purchase.Button.Interactable)
local failedCalls=market.PriceCalls
updated.OnClientEvent:Fire(service:Snapshot(data,true));assert(market.PriceCalls==failedCalls,'failed price lookup retried on every render')
market.PriceFailure=false;advance(15.1)
updated.OnClientEvent:Fire(service:Snapshot(data,true))
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='173' and market.PriceCalls==failedCalls+1)
-- A late response for the old subscription state must not replace a newer quote.
market.PriceDelay=.5;player.HasRobloxSubscription=false
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='Loading price...')
advance(.1);player.HasRobloxSubscription=true
advance(.41);assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='Loading price...','old in-flight price replaced the current request')
advance(.11);assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='173')
market.PriceDelay=0;market.FullPrice=12500;player.HasRobloxSubscription=false
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='12,500','price needs readable thousands separators')
local cachedCalls=market.PriceCalls
advance(60.1);market.FullPrice=11999
updated.OnClientEvent:Fire(service:Snapshot(data,true))
assert(active.Buy.Buttons.Purchase.PurchaseText.Text=='11,999' and market.PriceCalls==cachedCalls+1,'expired prices did not refresh on the next render')
press(active.Buy.Buttons.Purchase.Button)
assert(market.Prompts[1]==3752501192 and itemArea.Visible and not skinArea.Visible,'buy from catalog forced a page switch')
assert(not data.CrateInventory,'a purchase prompt granted a crate')
market.PromptProductPurchaseFinished:Fire(1,3752501192,false)
press(active.Buy.Buttons.View.Button)
assert(skinArea.Visible and not itemArea.Visible and #skinScroll:GetChildren()==7,'contents must be visible with zero owned crates')
assert(skinScroll['Ghost Trooper'].Icon.Image=='rbxassetid://'..load('icons').Trooper['Ghost Trooper'].IconID,'existing SkinArea icon behavior changed')
assert(skinScroll['Ghost Trooper'].Chance.Text=='16.6667% Chance','odds must use four decimals with the Chance suffix')
press(active.Buy.Buttons.Purchase.Button)
assert(#market.Prompts==2 and market.Prompts[2]==3752501192 and skinArea.Visible and not data.CrateInventory,'buy must also work from the contents page without granting a crate')
service:Receipt(player,{ProductId=3752501192,PurchaseId='paid-1'})
market.PromptProductPurchaseFinished:Fire(1,3752501192,true)
assert(hallow.Amount.Text=='1')
press(active.Buy.Buttons.Purchase.Button)
assert(gui:GetAttribute('CrateOpening') and not shop.Visible and camera.CameraType=='Scriptable')
assert(data.CrateInventory.Hallow.Paid==0 and table.find(data.OwnedSkins,'Ghost Trooper'),'grant must precede animation')
local clone=area.Hallow
assert(clone and clone~=crates.Hallow)
local intro=tracks[#tracks-1]
intro:GetMarkerReachedSignal('Whoosh'):Fire()
assert(clone.Sounds.Whoosh.PlayCalls==1 and not crates.Hallow.Sounds.Whoosh.PlayCalls)
advance(1.6)
local skin=area['Ghost Trooper'];assert(skin and skin:GetPivot().Position.Y>=1 and skin:GetPivot().Position.Y<5,'skin did not rise from SkinSpawn')
assert(not skin.UntrustedSourceScript,'source scripts were cloned into the scene')
local originalFacing=clone:FindFirstChild('SkinSpawn',true).WorldCFrame.LookVector
assert((skin:GetPivot().LookVector-originalFacing).Magnitude<1e-6,'rising skin rotated toward SkinDisplay orientation')
advance(1.6)
assert(claim.Visible and skin:GetPivot().Position.Y==5 and claimViewport.CurrentCamera)
assert(skinName.Visible and skinName.Text=='Ghost Trooper' and legacyName.Text=='Legacy label','the SkinPreview.SkinName label was not filled explicitly')
local previewWorld=claimViewport:FindFirstChild('CrateSkinPreview');assert(previewWorld and previewWorld['Ghost Trooper'])
local previewSkin=previewWorld['Ghost Trooper'];local before=previewSkin:GetPivot().LookVector
local rootBefore=previewSkin.HumanoidRootPart.Position
local worldBefore=skin:GetPivot()
advance(.3)
local angle=math.acos(math.clamp(previewSkin:GetPivot().LookVector:Dot(before),-1,1))
assert(math.abs(angle-math.rad(35)*.3)<1e-6,'claim rotation speed should be 35 degrees per second')
assert((previewSkin.HumanoidRootPart.Position-rootBefore).Magnitude<1e-6,'asymmetric skin is orbiting off to the side')
assert((skin:GetPivot().LookVector-originalFacing).Magnitude<1e-6 and (skin:GetPivot().Position-worldBefore.Position).Magnitude<1e-6,'world skin rotated after rising')
assert(math.abs(claimViewport.CurrentCamera.CFrame.Position.X-rootBefore.X)<1e-6,'camera targets the offset bounds instead of the body')
-- Complete turns must preserve the root position even for asymmetric bounds.
local actualPreview=load('preview')
local regressionViewport=node('ViewportFrame','Regression',gui)
local centered=actualPreview.new(regressionViewport,repo.Trooper['Ghost Trooper'],false)
local origin=centered.Model.HumanoidRootPart.Position
for _,degrees in {0,45,90,135,180,270,360} do
 centered:Step(math.rad(degrees))
 assert((centered.Model.HumanoidRootPart.Position-origin).Magnitude<1e-6,'off-center rotation at '..degrees)
end
centered:Destroy();regressionViewport:Destroy()
assert(tracks[#tracks].IsPlaying and tracks[#tracks].Looped,'claim idle is not playing')
press(claimButton)
assert(not claim.Visible and not gui:GetAttribute('CrateOpening') and shop.Visible and camera.CameraType=='Custom' and camera.FieldOfView==70)
assert(not area.Hallow and not area['Ghost Trooper'] and not claimViewport:FindFirstChild('CrateSkinPreview'))
assert(skinScroll['Ghost Trooper'].Chance.Text=='0.0000% Chance' and skinScroll['Hallow Knifer'].Chance.Text=='20.0000% Chance')
-- A lost response retries the same token without consuming a second crate.
assert(service:GrantEarned(player,'Hallow',2))
loseResponse=true
press(active.Buy.Buttons.Purchase.Button)
assert(active.Buy.Buttons.Purchase.OwnedText.Text=='Retry Opening')
assert(data.CrateInventory.Hallow.Earned==1)
press(active.Buy.Buttons.Purchase.Button)
assert(tokens[#tokens]==tokens[#tokens-1] and data.CrateInventory.Hallow.Earned==1)
player.CharacterRemoving:Fire()
assert(not gui:GetAttribute('CrateOpening') and not area.Hallow,'character removal did not cancel presentation')
assert(#data.OwnedSkins==2,'cancelling an opening changed its saved grant')
-- Restricted players see the authored restriction widgets and can open earned stock.
policyRestricted=true
local restrictedReply=service:Handle(player,'Purchase','Hallow')
assert(not restrictedReply.Ok and restrictedReply.Restricted)
updated.OnClientEvent:Fire(restrictedReply.Snapshot)
local purchaseFrame=active.Buy.Buttons.Purchase
-- One earned Hallow remains from the interrupted/recovered opening.
assert(purchaseFrame.OwnedText.Visible and purchaseFrame.OwnedText.Text=='Open' and not purchaseFrame.RestrictedLabel.Visible and not purchaseFrame.RestrictedIcon.Visible)
assert(not purchaseFrame.PurchaseText.Visible and not purchaseFrame.PurchaseIcon.Visible and purchaseFrame.Button.Interactable)
press(purchaseFrame.Button)
assert(gui:GetAttribute('CrateOpening'),'earned opening was blocked by paid-random policy')
player.CharacterRemoving:Fire()
assert(data.CrateInventory.Hallow.Earned==0)
assert(purchaseFrame.RestrictedLabel.Visible and purchaseFrame.RestrictedIcon.Visible and purchaseFrame.RestrictedLabel.Text=='Restricted')
assert(not purchaseFrame.PurchaseText.Visible and not purchaseFrame.PurchaseIcon.Visible and not purchaseFrame.OwnedText.Visible and not purchaseFrame.Button.Interactable)
local promptsBefore= #market.Prompts
press(purchaseFrame.Button)
assert(#market.Prompts==promptsBefore,'restricted UI prompted a Robux purchase')
-- Paid-only stock stays saved and cannot be opened while restricted.
data.CrateInventory.Hallow.Paid=1;stored.CrateInventory.Hallow.Paid=1
updated.OnClientEvent:Fire(service:Snapshot(data,false))
assert(purchaseFrame.RestrictedLabel.Visible and purchaseFrame.RestrictedIcon.Visible and not purchaseFrame.Button.Interactable)
-- A later eligible policy hides the restriction widgets and restores normal pricing.
data.CrateInventory.Hallow.Paid=0;stored.CrateInventory.Hallow.Paid=0
policyRestricted=false;service:PaidAllowed(player,true)
updated.OnClientEvent:Fire(service:Snapshot(data,true))
assert(not purchaseFrame.RestrictedLabel.Visible and not purchaseFrame.RestrictedIcon.Visible and purchaseFrame.PurchaseText.Visible and purchaseFrame.PurchaseIcon.Visible and purchaseFrame.Button.Interactable)
-- Actual tower skin cache notices off-sale skins unlocked by a crate.
local SkinModule={Trooper={Ghost={SkinName='Ghost Trooper',OnSale=false},Beach={SkinName='Beach Trooper',OnSale=true}}}
local owned={}
local function ownsSkin(name) return owned[name]==true end
''' +skin_grid+r'''
local built={['Beach Trooper']=true}
assert(skinGridComplete('Trooper',built))
owned['Ghost Trooper']=true
assert(not skinGridComplete('Trooper',built),'new off-sale crate reward remained hidden behind the cached skin grid')
built['Ghost Trooper']=true;assert(skinGridComplete('Trooper',built))
-- Actual ShopSystem page selection supports Inventory without any Currency page.
local InventoryUI=inventory;local itemFrameShop=shop
for _,name in {'Towers','Nametags','Contracts'} do node('Frame',name,shop) end
local toolbar=node('Frame','Buttons',shop)
for _,name in {'Inventory','Towers','Nametags','Contracts'} do node('Frame',name,toolbar) end
local function setToolbarSelected(frame,value) frame:SetAttribute('Selected',value) end
local function showNametagShop() end
local function showContractsShop() end
''' +sections+toggle+r'''
showShopSection('Inventory')
assert(inventory.Visible and not shop.Towers.Visible and toolbar.Inventory:GetAttribute('Selected'))
showShopSection('Towers')
assert(not inventory.Visible and shop.Towers.Visible and not toolbar.Inventory:GetAttribute('Selected'))
local before=inventory.Visible
gui:SetAttribute('CrateOpening',true)
showShopSection('Inventory');toggleShop()
assert(inventory.Visible==before and shop.Visible,'shop input interrupted a crate opening')
gui:SetAttribute('CrateOpening',nil)
market.PriceDelay=1;player.HasRobloxSubscription=true
script:Destroy();advance(1.1)
local afterDestroy=market.PriceCalls;player.HasRobloxSubscription=false
assert(market.PriceCalls==afterDestroy,'subscription price listener survived teardown')
local count=0;for _,entry in renderStep.Entries do if entry.Connected then count+=1 end end
assert(count==0 and #crateArea:GetChildren()==0 and #gadgets:GetChildren()==0,'opening/UI connections leaked')
print('Crate UI passed: catalog/detail/contents without ownership, receipt-only purchase, saved-before-animation, marker sounds, attachment rise, rotating idle preview, claim restoration, retry token and teardown')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'crate-ui.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
