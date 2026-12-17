"""Exercise actual queued-match endscreen reward math on victories and losses."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/StarterGui/GameGui/GameController.client.luau').read_text()
a=s.index('local Multiplier = 1',s.index('local queuedMultiplier = info:GetAttribute("MatchmakingRewardMultiplier")'))
b=s.index('\n\tif isFirstTimeMedal then',a)
hidden=(root/'Tower Defense R/ReplicatedStorage/GameModules/HiddenWaveRules.luau').read_text()
code='local HiddenRules=(function()\n'+hidden+'\nend)()\n'+r'''
local function payout(difficulty,wave,status,queuedMultiplier,flags)
 local modeBonus={Value=1}
 local info={Wave={Value=wave},GetAttribute=function() return nil end}
 local ReplicatedStorage={GameModules={WaitForChild=function() return HiddenRules end}}
 local require=function(module) return module end
 local folder={FindFirstChild=function(_,name) return flags and flags[name] and {Value=true} end}
 local workspace={Info={WaitForChild=function() return folder end}}
'''+s[a:b]+r'''
 return Coins,exp,gems,BP,Multiplier
end
local coins,xp,gems,event,mult=payout('Hard',32,'VICTORY',.79, {['Last Life']=true})
assert(coins==830 and xp==233 and gems==63 and event==158 and mult==.79)
coins,xp,gems,event,mult=payout('Hard',20,'GAME OVER',.79,{['Last Life']=true})
assert(coins==174 and xp==40 and gems==0 and event==87)
coins,xp,gems,event,mult=payout('Normal',26,'VICTORY',2.5,{['Death Wish']=true})
assert(coins==1250 and xp==438 and gems==113 and mult==2.5,'must use combined map/modifier multiplier once')
coins,xp,gems,event,mult=payout('Hard',32,'VICTORY',0,{})
assert(coins==0 and xp==0 and gems==0 and event==0)
print('Queued endscreen: combined multiplier applied once, loss rewards, victory rewards, event rewards and zero clamp passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
