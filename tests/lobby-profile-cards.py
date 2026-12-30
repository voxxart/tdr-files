"""Execute new profile layouts, live stats/loadouts, self hover and asynchronous selection safety."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R (Lobby)'
client=(base/'StarterPlayerScripts/ProfileCards.client.luau').read_text()
shop=(base/'ServerScriptService/ShopServer.server.luau').read_text()
server=shop[shop.index('ReplicatedStorage.GetPlayerProfile.OnServerInvoke'):shop.index('ReplicatedStorage.Events.TowerAward.OnServerInvoke')]
service=(base/'ServerScriptService/Matchmaking/Service.luau').read_text()
projection=service[service.index('local function profile('):service.index('function Service:Claim(')]+'\nreturn profile'
fixture=(root/'tests/fixtures/settings-engine.luau').read_text()
code='local fixture=(function()\n'+fixture+'\nend)()\nlocal client=[====['+client+']====]\nlocal server=[====['+server+']====]\nlocal projection=[====['+projection+']====]\n'+r'''
local signal=fixture.Signal
local function node(class,name,parent)
 local n=fixture.Node(class,name,parent);local mt=getmetatable(n);local index=mt.__index
 mt.__index=function(self,key) if self.Props[key]==false then return false end;return index(self,key) end
 if class=='Highlight' then n.OutlineColor={R=255,G=255,B=255} end
 return n
end
local function clone(value) if type(value)~='table' then return value end;local copy={};for k,v in value do copy[k]=clone(v) end;return copy end
local function match(color,r,g,b) return color.R==r and color.G==g and color.B==b end
local function run(kind)
 local players=node('Players','Players');local own=node('Player','Own',players);own.UserId=1;own.DisplayName='OwnDisplay'
 local other=node('Player','Other',players);other.UserId=2;other.DisplayName='OtherDisplay';players.LocalPlayer=own
 local playerGui=node('PlayerGui','PlayerGui',own);local gui=node('ScreenGui','MainGUI',playerGui)
 local window=node('Frame',if kind=='direct' then 'ProfileCard' else 'PlayerProfileCard',gui)
 local card=if kind=='nested' then node('Frame','ProfileCard',window) else window
 local area=node('Frame','PlayerInfoArea',card)
 node('TextLabel','PlayerName',area);node('TextLabel','Level',area)
 local avatar=node('ImageLabel','Icon',node('Frame','PlayerIcon',area))
 local stats=node('Frame','InviteArea',node('Frame','DetailedStats',area))
 for _,name in {'Wins','Loses','EasyWins','NormalWins','HardWins'} do node('TextLabel','Label',node('Frame',name,stats)) end
 local slots=node('Frame','SelectedTowers',area)
 for i=1,6 do
  local slot=node('Frame','Slot'..i,slots);local button=node('ImageButton','Button',slot)
  node('ImageLabel','Pattern',button);local stroke=node('UIStroke','UIStroke',button)
  node('UIGradient','Default',stroke);node('UIGradient','Excusive',stroke);node('TextLabel','Price',slot)
 end
 local close=node('ImageButton','Close',card)
 local world=node('Workspace','Workspace')
 local hit
 for _,p in {own,other} do
  p.Character=node('Model',p.Name..'Character',world);node('Part','Head',p.Character)
 end
 function players:GetPlayerFromCharacter(character)
  if character==own.Character then return own elseif character==other.Character then return other end
 end
 local vector={};vector.__index=vector
 function vector.__mul(v,n) return setmetatable({X=v.X*n,Y=v.Y*n,Z=v.Z*n},vector) end
 local direction=setmetatable({X=0,Y=0,Z=1},vector)
 world.CurrentCamera={ScreenPointToRay=function() return {Origin={},Direction=direction} end}
 function world:Raycast() return hit and {Instance=hit} end
 local mouse={Move=signal()};function own:GetMouse() return mouse end
 local input={InputBegan=signal(),TouchTap=signal(),GetMouseLocation=function() return {X=20,Y=20} end}
 local rep=node('Folder','Rep');local gm=node('Folder','GameModules',rep)
 node('ModuleScript','TowerIcons',gm).Key='icons';node('ModuleScript','TowerShop',rep).Key='shop'
 local remote=node('RemoteFunction','GetPlayerProfile',rep)
 local supplied={
  [1]={Username='Own',DisplayName='OwnDisplay',Level=10,Wins=20,Loses=3,EasyWins=4,NormalWins=5,HardWins=11,SelectedTowers={'Trooper'},SelectedSkins={'Festive Trooper'}},
  [2]={Username='Other',DisplayName='Other',Level=22,Wins=60,Losses=9,EasyWins=10,NormalWins=20,HardWins=30,SelectedTowers={'Mortar'},SelectedSkins={}},
  [99]={Username='RemoteMember',DisplayName='Remote Display',Level=30,Wins=90,Loses=12,EasyWins=15,NormalWins=25,HardWins=50,SelectedTowers={'Trooper'},SelectedSkins={}},
 }
 local reads=0;local pauseProfile;local pauseThumb;local warnings={};local jobs={}
 function remote:InvokeServer(target)
  reads+=1;local id=if type(target)=='number' then target else target.UserId
  local copy=clone(supplied[id])
  if pauseProfile==id then coroutine.yield('profile') end
  return copy
 end
 function players:GetUserThumbnailAsync(id)
  if pauseThumb==id then coroutine.yield('thumbnail') end
  return 'thumbnail-'..id,true
 end
 local tasks={wait=function(seconds) return coroutine.yield(seconds) end,spawn=function(fn,...)
  local co=coroutine.create(fn);local ok,waiting=coroutine.resume(co,...);assert(ok,waiting)
  if coroutine.status(co)~='dead' then table.insert(jobs,{Co=co,Waiting=waiting}) end
  return co
 end}
 local script=node('LocalScript','ProfileCards')
 local env=setmetatable({workspace=world,script=script,game={GetService=function(_,name)
  return ({Players=players,UserInputService=input,ReplicatedStorage=rep})[name]
 end},task=tasks,Color3={fromRGB=function(r,g,b) return {R=r,G=g,B=b} end},
 RaycastParams={new=function() return {} end},Enum={RaycastFilterType={Exclude='Exclude'},ThumbnailType={HeadShot='HeadShot'},ThumbnailSize={Size420x420='420'},UserInputType={MouseButton1='MouseButton1'}},
 Instance={new=function(class) local n=node(class,class);if class=='BindableEvent' then n.Event=signal();function n:Fire(...) self.Event:Fire(...) end end;return n end},
 require=function(key)
  if type(key)=='table' then key=key.Key end
  if key=='shop' then return {Trooper={PlacementCost=200,ShopLayout='Starter'},Mortar={PlacementCost=500,ShopLayout='Advanced'}} end
  if key=='icons' then return {Trooper={Trooper={IconID=100},['Festive Trooper']={IconID=101}},Mortar={Mortar={IconID=200}}} end
  error('unexpected dependency: '..tostring(key))
 end,warn=function(...) table.insert(warnings,table.pack(...)) end},{__index=getfenv()})
 local fn=assert(loadstring(client));setfenv(fn,env);fn()
 assert(not window.Visible and reads==0 and #jobs==1,'closed card started profile requests or another worker')
 local function click(p,processed)
  hit=p.Character.Head;input.InputBegan:Fire({UserInputType='MouseButton1'},processed or false)
 end
 local function resume(job)
  local ok,waiting=coroutine.resume(job.Co);assert(ok,waiting);job.Waiting=waiting
 end
 local worker=jobs[1]
 hit=own.Character.Head;mouse.Move:Fire()
 local selfHighlight=own.Character.LocalHoverHighlight
 assert(selfHighlight and match(selfHighlight.OutlineColor,70,70,70) and selfHighlight.FillTransparency==1)
 mouse.Move:Fire();assert(own.Character.LocalHoverHighlight==selfHighlight,'hover recreated its highlight every move')
 own.Character=node('Model','RespawnedOwnCharacter',world);node('Part','Head',own.Character)
 hit=own.Character.Head;mouse.Move:Fire()
 assert(selfHighlight.Destroyed and match(own.Character.LocalHoverHighlight.OutlineColor,70,70,70),'self-hover was not rebound after respawn')
 selfHighlight=own.Character.LocalHoverHighlight
 hit=other.Character.Head;mouse.Move:Fire()
 assert(selfHighlight.Destroyed and match(other.Character.LocalHoverHighlight.OutlineColor,255,255,255),'other hover changed from its existing default')
 click(own,true);assert(reads==0)
 click(own)
 assert(window.Visible and card.Visible and window:GetAttribute('PlayerUserId')==1)
 assert(area.PlayerName.Text=="OwnDisplay (@Own)" and area.Level.Text=='Lvl. 10' and avatar.Image=='thumbnail-1')
 assert(stats.Wins.Label.Text=='20' and stats.Loses.Label.Text=='3' and stats.HardWins.Label.Text=='11')
 assert(slots.Slot1.Button.Pattern.Image=='rbxassetid://101' and slots.Slot1.Price.Text=='$200')
 assert(slots.Slot2.Button.Pattern.Image=='' and slots.Slot2.Price.Text=='$0')
 local old=reads;supplied[1].Loses=4;supplied[1].Level=11;resume(worker)
 assert(reads==old+1 and stats.Loses.Label.Text=='4' and area.Level.Text=='Lvl. 11','existing refresh did not update stats')
 supplied[1].DisplayName=nil;resume(worker);assert(area.PlayerName.Text=='Own','missing display name did not fall back to username')
 supplied[1].DisplayName='';resume(worker);assert(area.PlayerName.Text=='Own','empty display name did not fall back to username')
 supplied[1].DisplayName='OwnDisplay'
 click(other);assert(stats.Loses.Label.Text=='9' and slots.Slot1.Button.Pattern.Image=='rbxassetid://200')
 assert(match(slots.Slot1.Button.UIStroke.Color,255,89,89))
 close.Activated:Fire();assert(not window.Visible and not card.Visible and window:GetAttribute('PlayerUserId')==nil)
 old=reads;resume(worker);assert(reads==old,'closed card polled profile data')
 gui.OpenMatchmakingProfile:Fire({UserId=99,Name='RemoteMember'})
 assert(window.Visible and stats.Loses.Label.Text=='12' and area.PlayerName.Text=="Remote Display (@RemoteMember)",'cross-server profile could not open')
 window.Visible=false;old=reads;resume(worker);assert(reads==old,'external close left stale refresh work')
 hit=own.Character.Head;input.TouchTap:Fire({{X=20,Y=20}},false);assert(window.Visible and area.PlayerName.Text=="OwnDisplay (@Own)")
 -- Older avatar/profile RPCs cannot overwrite a newly selected player.
 pauseThumb=2;click(other);local thumbnailJob=jobs[#jobs];assert(thumbnailJob.Waiting=='thumbnail')
 click(own);assert(avatar.Image=='thumbnail-1');resume(thumbnailJob);assert(avatar.Image=='thumbnail-1')
 pauseThumb=nil;pauseProfile=1
 local opening=coroutine.create(function() click(own) end);assert(coroutine.resume(opening))
 click(other);local ok,err=coroutine.resume(opening);assert(ok,err)
 assert(area.PlayerName.Text=="Other" and stats.Loses.Label.Text=='9')
 pauseProfile=nil;click(own);pauseProfile=1;resume(worker);assert(worker.Waiting=='profile')
 click(other);resume(worker);assert(area.PlayerName.Text=="Other")
 pauseProfile=nil
 script.Destroying:Fire();assert(not window.Visible and not other.Character:FindFirstChild('LocalHoverHighlight'))
 resume(worker);assert(coroutine.status(worker.Co)=='dead')
 for _,connection in mouse.Move.Entries do assert(not connection.Connected) end
 for _,connection in input.InputBegan.Entries do assert(not connection.Connected) end
 for _,connection in gui.OpenMatchmakingProfile.Event.Entries do assert(not connection.Connected) end
 assert(#warnings==0)
end
for _,kind in {'direct','nested','legacy-name'} do run(kind) end
-- Execute the actual public/cross-server projections, including legacy spelling compatibility.
local target=node('Player','Target');target.UserId=20;target.DisplayName='TargetDisplay'
local data={[20]={Level=5,Wins=12,Loses=0,Losses=8,EasyWins=3,NormalWins=4,HardWins=5,SelectedTowers={'Trooper'},SelectedSkins={},CompletedMaps={private=true},HighestWaves={private=true}}}
local rep={GetPlayerProfile={}}
local env=setmetatable({ReplicatedStorage=rep,data=data,matchmaking={GetProfile=function(_,_,id) return id==99 and {Username='Remote',Loses=7} or nil end}},{__index=getfenv()})
local fn=assert(loadstring(server));setfenv(fn,env);fn()
local snapshot=rep.GetPlayerProfile.OnServerInvoke({},target)
assert(snapshot.Loses==0 and snapshot.Wins==12 and not snapshot.CompletedMaps and not snapshot.HighestWaves)
data[20].Loses=nil;snapshot=rep.GetPlayerProfile.OnServerInvoke({},target);assert(snapshot.Loses==8 and data[20].Loses==nil,'read path rewrote saved data')
assert(rep.GetPlayerProfile.OnServerInvoke({},99).Loses==7 and not rep.GetPlayerProfile.OnServerInvoke({},100))
fn=assert(loadstring(projection));local profile=fn();snapshot=profile(target,data[20])
assert(snapshot.Loses==8 and snapshot.SelectedTowers[1]=='Trooper' and not snapshot.CompletedMaps and not snapshot.HighestWaves)
data[20].Loses=2;assert(profile(target,data[20]).Loses==2)
print('Lobby profiles passed: new direct/nested layout, five stat Label fields, Loses/Losses compatibility, local/cross-server projections, no map-index dependency, unchanged six-slot loadouts, self/other hover, PC/touch input, live refresh, stale RPC/thumbnail rejection and cleanup')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'lobby-profiles.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
