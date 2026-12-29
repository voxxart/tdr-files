"""Run the actual elevator batch: commit profiles before allowing teleport."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
source=(root/'Tower Defense R (Lobby)/ServerScriptService/ElevatorManager.server.luau').read_text()
source=source[source.index('local function beginTeleport(state)'):source.index('local function startCountdown(state)')]
code='local source=[====['+source+'\nreturn beginTeleport]====]\n'+r'''
local Players={};local group={{Name='A',Parent=Players},{Name='B',Parent=Players}}
local state;local membership;local calls;local removed;local store;local hook
local function reset()
 state={phase='countdown',batchToken=0,players=table.clone(group),config={FindFirstChild=function() end},display={TimeUntilTeleport={}}}
 membership={[group[1]]=state,[group[2]]=state};calls={};removed={};hook=nil
 store={SavePlayerData=function(p) table.insert(calls,'save '..p.Name);if hook then return hook(p) end;return true end}
end
local env=setmetatable({Players=Players,DEFAULT_PLACE_ID=123,TELEPORT_TIMEOUT=45,REQUEST_RETRIES=3,
 HttpService={GenerateGUID=function() return 'reserved' end},Instance={new=function() return {} end},
 movingEvent={FireClient=function() end},isAlive=function() return true end,
 TeleportService={TeleportAsync=function(_,_,players)
  for _,p in players do assert(table.find(calls,'save '..p.Name),'teleported before profile save') end
  table.insert(calls,'teleport');envResult=players
 end},task={delay=function() end,wait=function() end},
 removePlayer=function(p) membership[p]=nil;table.insert(removed,p) end},{__index=getfenv()})
local fn=assert(loadstring(source));setfenv(fn,env)
local function run()
 env._G={ShopServer=store};env.playerElevator=membership;fn()(state)
end
reset();run();assert(calls[1]=='save A' and calls[2]=='save B' and calls[3]=='teleport' and #envResult==2)
reset();hook=function(p) return p==group[1] end;run();assert(#removed==1 and removed[1]==group[2] and #envResult==1 and envResult[1]==group[1])
reset();hook=function(p) if p==group[2] then membership[group[1]]=nil end;return true end;run();assert(#envResult==1 and envResult[1]==group[2],'departed player remained in saved snapshot')
reset();store=nil;run();assert(#removed==2 and #calls==0,'missing profile store permitted teleport')
reset();hook=function() error('save failure') end;run();assert(#removed==2 and not table.find(calls,'teleport'))
reset();hook=function() state.batchToken+=1;return true end;run();assert(not table.find(calls,'teleport'),'cancelled batch teleported after yielding save')
print('Elevator handoff passed: save-before-teleport, failed/missing saves excluded, cancelled batch cannot teleport')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'handoff.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
