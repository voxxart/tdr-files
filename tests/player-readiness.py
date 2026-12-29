"""Actual server readiness handshake and real-time startup countdown."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
source=(root/'Tower Defense R/ServerScriptService/Simulation/PlayerReadiness.luau').read_text()
fixture=(root/'tests/fixtures/settings-engine.luau').read_text()
code='local fixture=(function()\n'+fixture+'\nend)()\nlocal source=[====['+source+']====]\n'+r'''
local node=fixture.Node;local now=52.34999999999979
local players=node('Players','Players');players.PlayerRemoving=fixture.Signal()
local rep=node('Folder','Rep');local events=node('Folder','Events',rep)
local world=node('Workspace','Workspace')
local function make(id)
 local p=node('Player','P'..id,players);p.UserId=id
 local c=node('Model','Character',world);p.Character=c;node('Part','HumanoidRootPart',c);node('Humanoid','Humanoid',c).Health=100
 for _,name in {'Cash','Kills','PlacedTowers'} do node('NumberValue',name,p) end
 return p
end
local p1,p2=make(1),make(2);local roster={p1,p2}
function players:GetPlayers() return roster end
local env=setmetatable({workspace=world,game={GetService=function(_,name) return if name=='Players' then players else rep end},
 Instance={new=function(class) local n=node(class,class);n.OnServerEvent=fixture.Signal();return n end},
 task={wait=function(seconds) return coroutine.yield(seconds) end},os={clock=function() return now end}},{__index=getfenv()})
local fn=assert(loadstring(source));setfenv(fn,env);local Ready=fn();local remote=events.PlayerLoaded
remote.OnServerEvent:Fire(p1);assert(not Ready.Any(),'client bypassed profile loading')
p1:SetAttribute('DataLoaded',true);assert(not Ready.Any(),'loaded data alone bypassed the client handshake')
local root=p1.Character.HumanoidRootPart;root.Parent=nil;remote.OnServerEvent:Fire(p1);assert(not Ready.Any())
root.Parent=p1.Character;remote.OnServerEvent:Fire(p1,p2);assert(Ready.Any(),'valid own-character handshake failed')
assert(p2:GetAttribute('DataLoaded')~=true)
p1:SetAttribute('DataLoaded',false);assert(not Ready.Any())
local waited=false;local waiter=coroutine.create(function() waited=Ready.WaitForOne() end)
assert(coroutine.resume(waiter));assert(not waited)
p1:SetAttribute('DataLoaded',true);assert(coroutine.resume(waiter));assert(waited)
local active=true;local ticks={};local done=false
local function start()
 done=false;ticks={}
 local co=coroutine.create(function() done=Ready.Countdown(20,function() return active end,function(value) table.insert(ticks,{At=now,Value=value}) end) end)
 assert(coroutine.resume(co));return co
end
local function step(co,dt)
 now+=dt;if coroutine.status(co)~='dead' then local ok,err=coroutine.resume(co);assert(ok,err) end
end
local began=now;local co=start();assert(ticks[1].Value==20,'roundoff made the initial counter 21 seconds')
for _=1,199 do step(co,.1) end;assert(not done)
step(co,.1);assert(done and ticks[#ticks].Value==0 and now-began>=20-1e-7)
-- Losing the last ready player resets the countdown. Another ready player must get all 20 seconds.
co=start();step(co,8);p1:SetAttribute('DataLoaded',false);step(co,.1);assert(ticks[#ticks].Value==nil)
step(co,50);assert(not done)
p2:SetAttribute('DataLoaded',true);remote.OnServerEvent:Fire(p2);step(co,.1);began=now
assert(ticks[#ticks].Value==20)
step(co,19.9);assert(not done);step(co,.1);assert(done and now-began>=20-1e-7)
-- Respawning requires acknowledgement for the new character; stopped matches cancel the timer.
p2.Character=node('Model','NewCharacter',world);assert(not Ready.Any())
active=true;co=start();active=false;step(co,.1);assert(coroutine.status(co)=='dead' and not done)
players.PlayerRemoving:Fire(p1);players.PlayerRemoving:Fire(p2)
print('Player readiness passed: server data/character/stats checks, own-player handshake, no early timer, exact 20 real seconds, ready-player loss/reset, respawn invalidation and match cancellation')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'player-readiness.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
