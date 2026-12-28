"""Execute the match crate endscreen client: visibility only, saved results and cleanup."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
client=(root/'Tower Defense R/StarterGui/GameGui/MatchCrateRewards.client.luau').read_text()
fixture=(root/'tests/fixtures/settings-engine.luau').read_text()
code='local fixture=(function()\n'+fixture+'\nend)()\nlocal source=[====['+client+']====]\n'+r'''
local node=fixture.Node
local world=node('Workspace','Workspace');local info=node('Folder','Info',world)
local message=node('StringValue','Message',info);message.Value=''
info:SetAttribute('MatchCrateRewardMatchId','match-1')
local gui=node('ScreenGui','GameGui');local screen=node('Frame','EndScreen',gui);screen.Visible=false
local rewards=node('Frame','Rewards',node('Frame','Rewards',screen))
local hallow=node('Frame','Hallow',rewards);local lovely=node('Frame','Lovely Crate',rewards);local deluxe=node('Frame','Deluxe',rewards)
local label=node('TextLabel','Text',hallow);label.Text='Do not change me'
local coins=node('Frame','Coins',rewards);coins.Visible=true
local player=node('Player','LocalPlayer')
local script=node('LocalScript','MatchCrateRewards',gui)
local rep=node('Folder','Rep');local modules=node('Folder','GameModules',rep);local catalogModule=node('ModuleScript','CrateDefinitions',modules)
local catalog={Hallow={OnSale=true},Lovely={OnSale=true,DisplayName='Lovely Crate'},Deluxe={OnSale=false},Third={OnSale=true}}
local payloads={both={MatchId='match-1',Crates={'Hallow','Lovely'}},one={MatchId='match-1',Crates={'Lovely'}},
 none={MatchId='match-1',Crates={}},old={MatchId='old',Crates={'Hallow'}},third={MatchId='match-1',Crates={'Third'}},
 badList={MatchId='match-1',Crates='Hallow'},badId={MatchId=7,Crates={'Hallow'}},unknown={MatchId='match-1',Crates={'Unknown',false,7}}}
local http={JSONDecode=function(_,raw) return assert(payloads[raw],'invalid JSON') end}
local env=setmetatable({workspace=world,script=script,game={GetService=function(_,name)
 return if name=='Players' then {LocalPlayer=player} elseif name=='ReplicatedStorage' then rep else http
end},require=function(module) assert(module==catalogModule);return catalog end},{__index=getfenv()})
local fn=assert(loadstring(source));setfenv(fn,env);fn()
assert(not hallow.Visible and not lovely.Visible and not deluxe.Visible and coins.Visible and not screen.Visible)
player:SetAttribute('MatchCrateRewardResult','both')
assert(not hallow.Visible and not lovely.Visible,'result showed before a victory')
message.Value='VICTORY';assert(hallow.Visible and lovely.Visible and not deluxe.Visible)
assert(label.Text=='Do not change me' and coins.Visible and not screen.Visible,'client changed more than crate visibility')
player:SetAttribute('MatchCrateRewardResult','one');assert(not hallow.Visible and lovely.Visible)
player:SetAttribute('MatchCrateRewardResult','none');assert(not hallow.Visible and not lovely.Visible)
player:SetAttribute('MatchCrateRewardResult','both');message.Value='GAME OVER';assert(not hallow.Visible and not lovely.Visible,'loss displayed a crate')
message.Value='VICTORY';info:SetAttribute('MatchCrateRewardMatchId','match-2');assert(not hallow.Visible and not lovely.Visible,'previous match result leaked into another match')
info:SetAttribute('MatchCrateRewardMatchId','match-1')
player:SetAttribute('MatchCrateRewardResult','old');assert(not hallow.Visible and not lovely.Visible)
for _,raw in {'broken','badList','badId','unknown'} do
 player:SetAttribute('MatchCrateRewardResult',raw);assert(not hallow.Visible and not lovely.Visible)
end
player:SetAttribute('MatchCrateRewardResult','third')
local third=node('Frame','Third',rewards);assert(third.Visible,'late-replicated reward frame did not update')
player:SetAttribute('MatchCrateRewardResult',nil);assert(not third.Visible)
-- A fresh script instance reads a previously confirmed result immediately.
script.Destroying:Fire();player:SetAttribute('MatchCrateRewardResult','both')
assert(not hallow.Visible and not lovely.Visible,'destroyed client retained a result listener')
local second=node('LocalScript','MatchCrateRewards2',gui);env.script=second
local again=assert(loadstring(source));setfenv(again,env);again()
assert(hallow.Visible and lovely.Visible)
second.Destroying:Fire()
local function connections(signal)
 local count=0;for _,entry in signal.Entries do if entry.Connected then count+=1 end end;return count
end
assert(connections(player:GetAttributeChangedSignal('MatchCrateRewardResult'))==0)
assert(connections(info:GetAttributeChangedSignal('MatchCrateRewardMatchId'))==0 and connections(message.Changed)==0 and connections(rewards.ChildAdded)==0)
assert(coins.Visible and label.Text=='Do not change me')
print('Match crate UI passed: saved/current victory only, independent frames, no losses/stale results, late frames/observers, unchanged other UI and full listener cleanup')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'match-crate-rewards-ui.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
