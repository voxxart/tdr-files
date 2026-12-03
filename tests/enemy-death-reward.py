"""Execute the actual kill bonus, split and authoritative notification path."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
s=(root/'Tower Defense R/ServerScriptService/EnemySystem/DeathReward.luau').read_text()
code=r'''
local function node(kind,children)
 local n={Class=kind,Children=children or {}}
 function n:IsA(k) return self.Class==k end
 function n:FindFirstChild(k) return self.Children[k] end
 function n:WaitForChild(k) return assert(self.Children[k],k) end
 return n
end
local function player()
 local p=node('Player',{Cash=node('IntValue')});p.Children.Cash.Value=10;return p
end
local a,b,c=player(),player(),player()
local roster={a,b,c}
local sent,orbSent={},{}
local remote=node('RemoteEvent');function remote:FireClient(...) table.insert(sent,table.pack(...)) end
local orbs=node('RemoteEvent');function orbs:FireClient(...) table.insert(orbSent,table.pack(...)) end
local events=node('Folder',{EnemyReward=remote,TowerEffects=node('Folder',{FarmOrbs=orbs})})
local rep=node('Folder',{Events=events})
local game={GetService=function(_,name) return if name=='Players' then {GetPlayers=function() return roster end} else rep end}
local Reward=(function()
'''+s+r'''
end)()
local function enemy(amount,class)
 local value=node(class or 'IntValue');value.Value=amount
 return {Dead=true,Model=node('Model',{EnemyStats=node('Folder',{Reward=value})})}
end
local pos={}
local r=enemy(100)
assert(Reward.Pay(r,pos)==99)
for _,p in roster do assert(p.Children.Cash.Value==43) end
assert(#sent==3 and sent[1][2]==33 and sent[1][3]==pos and #orbSent==3)
assert(Reward.Pay(r,pos)==0 and #sent==3,'reentrant/double death paid again')
assert(Reward.Pay({Dead=true,Model=node('Model')},pos)==0)
assert(Reward.Pay(enemy(100,'NumberValue'),pos)==0)
assert(Reward.Pay(enemy(-3),pos)==0 and Reward.Pay(enemy(0),pos)==0)
assert(Reward.Pay(enemy(2),pos)==0,'rounding must not mint cash when reward is smaller than roster')
local alive=enemy(100);alive.Dead=false;assert(Reward.Pay(alive,pos)==0)
local removed=enemy(100);removed.Cleaned=true;assert(Reward.Pay(removed,pos)==0)
roster={};assert(Reward.Pay(enemy(100),pos)==0)
roster={a,node('Player')}
assert(Reward.Pay(enemy(80),pos)==80 and a.Children.Cash.Value==123,'unloaded players without Cash are not recipients')
assert(#sent==4 and sent[4][2]==80)
print('Enemy death rewards: equal whole-cash split, no duplicates, invalid/missing rewards, no recipients and private feedback passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
