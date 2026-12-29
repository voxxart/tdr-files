"""Execute bounded profile read recovery; failed reads never become new profiles."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
source=(root/'Tower Defense R/ServerScriptService/Simulation/ProfileLoader.luau').read_text()
code='local Loader=(function()\n'+source+'\nend)()\n'+r'''
local now,reads,reports,present=0,0,0,true
local options={Now=function() return now end,Present=function() return present end,Wait=function(t) now+=t end,
 Report=function() reports+=1 end,Jitter=function() return .1 end}
options.Read=function() reads+=1;if reads<=6 then error('transient datastore failure') end;return {Level=42,EquippedFlairs='HiddenWave',Coins=900} end
local ok,data=Loader.Read(options)
assert(ok and reads==7 and reports==6 and now>30 and data.Level==42 and data.Coins==900)
now=0;reads=0;reports=0
options.Read=function() reads+=1;return nil end
ok,data=Loader.Read(options);assert(ok and data==nil and reads==2 and now==1,'new data was not confirmed with a second fresh read')
now=0;reads=0
options.Read=function() reads+=1;return if reads==1 then nil else {Coins=777,EquippedFlairs='Sunset'} end
ok,data=Loader.Read(options);assert(ok and reads==2 and data.Coins==777,'late teleport handoff became defaults')
now=0;reads=0;reports=0;options.Attempts=4
options.Read=function() reads+=1;error('unavailable') end
ok,data=Loader.Read(options);assert(not ok and data==nil and reads==4 and reports==4,'failed reads must never create defaults')
now=0;reads=0
options.Read=function() reads+=1;return 'corrupt record' end
ok,data=Loader.Read(options);assert(not ok and not data and reads==4)
now=0;reads=0;options.Attempts=10
options.Budget=function() return now>=2 end
options.Read=function() reads+=1;return {Level=9} end
ok,data=Loader.Read(options);assert(ok and reads==1 and now==2,'empty budget consumed retries or issued reads')
now=0;reads=0;options.Timeout=2;options.Budget=function() return false end
ok,data=Loader.Read(options);assert(not ok and reads==0 and now==2)
now=0;reads=0;options.Timeout=90;options.Budget=nil
options.Read=function() reads+=1;error('unavailable') end
options.Wait=function(t) now+=t;present=false end
ok,data=Loader.Read(options);assert(not ok and reads==1)
print('Profile loader passed: long transient recovery, two fresh nil confirmations, late handoff, no failed-read defaults, invalid data, budget waits, deadline and disconnect cancellation')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'profile-loader.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
