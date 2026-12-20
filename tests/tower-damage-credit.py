"""Execute actual direct damage and primary accounting for blocked and partial hits."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
base=root/'Tower Defense R/ServerScriptService/TowerSystem'
damage=(base/'DirectDamage.luau').read_text();primary=(base/'PrimaryAttack.luau').read_text()
resistance=(root/'Tower Defense R/ReplicatedStorage/GameModules/EnemyResistance.luau').read_text()
code='local Resistance=(function()\n'+resistance+'\nend)()\n'+r'''
local function node(children)
 local n={Parent=true}
 for k,v in children or {} do n[k]=v end
 function n:FindFirstChild(k) return self[k] end
 function n:GetAttribute() return nil end
 return n
end
local Match={Capture=function() return 1 end,IsCurrent=function() return true end}
local game={ServerScriptService={EnemySystem={EnemyRuntime={Get=function() end}},Simulation={MatchService=Match}},
 ReplicatedStorage={GameModules={WaitForChild=function() return Resistance end,CombatProfiles={Resolve=function() return 'Melee' end}}}}
local require=function(m) return m end
local Direct=(function()
'''+damage+r'''
end)()
local script={Parent={DirectDamage=Direct}}
local task={spawn=function() error('unexpected task') end}
local Primary=(function()
'''+primary+r'''
end)()
local cfg=node({Damage={Value=10},TotalDamage={Value=0}})
local tower=node({Config=cfg})
local sounds=0
local stats=node({Health={Value=100},Lead={Value=true,IsA=function(_,kind) return kind=='BoolValue' end},LeadSound={Play=function() sounds+=1 end}})
local enemy=node({EnemyStats=stats})
local questCredit=0
local animations=0
local attack=Primary.new({Tower={QuestHit=function(_,target,amount) assert(target==enemy);questCredit+=amount end,Ammo=function() return true end,FaceTarget=function() end},Towers={},
 IsCorrupted=function() return false end,Info=node(),MobsFolder={},Effects={},
 Animate={FireAllClients=function() animations+=1 end},GetPlayers=function() return {} end})
attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==100 and cfg.TotalDamage.Value==0 and sounds==1 and animations==1)
cfg.LeadDetection={Value=false};attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==100 and cfg.TotalDamage.Value==0 and sounds==2)
cfg.LeadDetection.Value=true;attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==90 and cfg.TotalDamage.Value==10)
stats.Health.Value=5;attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==0 and cfg.TotalDamage.Value==15,'overkill inflated counter')
stats.Health.Value=100;stats.Invincible={};attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==100 and cfg.TotalDamage.Value==15)
stats.Invincible=nil;stats.ShieldHealth=node({Health={Value=4}})
attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==100 and stats.ShieldHealth.Health.Value==0 and cfg.TotalDamage.Value==19)
stats.Defense=node({DefenseValue={Value=1}});attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==95 and cfg.TotalDamage.Value==24,'defense reduction not reflected')
stats.Defense.DefenseValue.Value=10000;attack(tower,nil,cfg,enemy)
assert(stats.Health.Value==95 and cfg.TotalDamage.Value==24,'zero-damage hit credited')
assert(questCredit==24,'quest damage must match actual capped damage, excluding blocked hits')

-- Real primary attacks use the authored tier, after ordinary defense.
stats.ShieldHealth=nil;stats.Defense=nil;cfg.LeadDetection.Value=false;cfg.Damage.Value=500
stats.ArmorValue={Value=1,IsA=function(_,kind) return kind=='IntValue' end}
for tier,expected in {400,300,200,100,5,0} do
 stats.ArmorValue.Value=tier;stats.Health.Value=1000
 local before=cfg.TotalDamage.Value;local quests=questCredit
 attack(tower,nil,cfg,enemy)
 assert(stats.Health.Value==1000-expected and cfg.TotalDamage.Value==before+expected and questCredit==quests+expected,'primary tier '..tier)
 cfg.LeadDetection.Value=true;stats.Health.Value=1000
 attack(tower,nil,cfg,enemy);assert(stats.Health.Value==500,'detection must bypass tier '..tier)
 cfg.LeadDetection.Value=false
end
cfg.Damage.Value=100;stats.ArmorValue.Value=1;stats.Defense=node({DefenseValue={Value=.5}});stats.Health.Value=1000
attack(tower,nil,cfg,enemy);assert(stats.Health.Value==946,'defense rounds 100/1.5 to 67, armor I rounds to 54')
stats.ShieldHealth=node({Health={Value=7}});local before=cfg.TotalDamage.Value
attack(tower,nil,cfg,enemy);assert(stats.Health.Value==946 and stats.ShieldHealth.Health.Value==0 and cfg.TotalDamage.Value==before+7,'armor shield credit must cap without overflow')
stats.ShieldHealth=nil;stats.ArmorValue.Value=5;cfg.Damage.Value=10;before=questCredit
attack(tower,nil,cfg,enemy);assert(questCredit==before,'tier V rounded zero must not farm credit')
print('Tower damage credit: blocked lead/false detection, animations, invincibility, overkill, shields and reduced/zero damage passed')
'''
with tempfile.NamedTemporaryFile(mode='w',suffix='.luau') as f:
 f.write(code);f.flush();subprocess.run(['/workspace/tools/luau-0.745/luau',f.name],check=True)
