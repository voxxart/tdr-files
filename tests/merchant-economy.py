"""Actual Merchant drain, orb targeting and reference-counted income reductions."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1];base=root/'Tower Defense R/ServerScriptService'
paths={'fixture':root/'tests/fixtures/settings-engine.luau','geometry':root/'tests/fixtures/projectile-engine.luau','economy':base/'EnemyAttacks/MerchantEconomy.luau','merchant':base/'EnemyAttacks/Behaviors/Merchant.luau','ledger':base/'Simulation/ResourceLedger.luau','lifetime':base/'Simulation/WaveLifetime.luau','targeting':base/'EnemyAttacks/Targeting/NearestTower.luau'}
code='local sources={}\n'+''.join(f'sources.{key}=[====[{path.read_text()}]====]\n' for key,path in paths.items())
code+=r'''
local fixture=assert(loadstring(sources.fixture))();local geo=assert(loadstring(sources.geometry))()(fixture);local node=geo.Node;local V=geo.Vector3
local function value(parent,name,v,class) local n=node(class or 'NumberValue',name,parent);n.Value=v;return n end
local world=node('Workspace','Workspace');local towers=node('Folder','Towers',world);local mobs=node('Folder','Mobs',world);local visual=node('Folder','Visual',world)
local info=node('Folder','Info',world);local wave=value(info,'Wave',1);value(info,'GameSpeed',1)
local rep=node('Folder','Rep');local events=node('Folder','Events',rep)
local animate=node('RemoteEvent','AnimateEnemy',events);function animate:FireAllClients() end
local debuff=node('RemoteEvent','MoneyDebuff',events);local notices=0;function debuff:FireClient() notices+=1 end
local merchantEvents=node('Folder','Merchant',node('Folder','HardmodeEvents',events));local orbEvent=node('RemoteEvent','Orb',merchantEvents)
local orbTarget;function orbEvent:FireAllClients(_,target) orbTarget=target end
local template=node('Part','EcoDebuff',node('Folder','Particle',rep));value(template,'DebuffWave',0);node('TextLabel','Disappears',node('BillboardGui','Immune',template))
local players=node('Folder','Players');function players:GetPlayers() return self:GetChildren() end
for i,cash in {2500,999,0,-50} do local p=node('Player','P'..i,players);value(p,'Cash',cash,'IntValue') end
node('Player','NoCash',players)
local beat=fixture.Signal();local now,generation,valid=0,1,true;local records={}
local Match={Capture=function() return generation end,IsCurrent=function(g) return valid and g==generation end,Now=function() return now end,
 Wait=function(g,seconds,active) now+=seconds;return valid and g==generation and active() end}
Match.ForEnemy=function() return Match end
local modules={match=Match,runtime={Get=function(enemy) return records[enemy] end},mob={FacePart=function() end}}
local game={ServerScriptService={Simulation={MatchService='match',ResourceLedger='ledger',WaveLifetime='lifetime'},EnemySystem={EnemyRuntime='runtime'},Main={Mob='mob'}},
 GetService=function(_,name) return if name=='ReplicatedStorage' then rep elseif name=='Players' then players else {Heartbeat=beat} end}
local env=setmetatable({game=game,workspace=world,script={Parent={Targeting={NearestTower='targeting'},Parent={MerchantEconomy='economy',Targeting={NearestTower='targeting'}}}},
 Instance=geo.Instance,Vector3=V,Random={new=function() return {NextNumber=function(_,a) return a end} end}},{__index=getfenv()})
local function load(id)
 if modules[id] then return modules[id] end
 local fn=assert(loadstring(sources[id],id));setfenv(fn,env);modules[id]=fn();return modules[id]
end
env.require=load
local Economy=load('economy');local Merchant=load('merchant')
local function advance(dt) now+=dt;beat:Fire(dt) end
local function enemy()
 local e=node('Model','Merchant',mobs);local stats=node('Folder','EnemyStats',e)
 value(stats,'DebuffPercent',1);local health=value(stats,'Health',100);value(stats,'Speed',8);value(stats,'OrigSpeed',8)
 local hit=node('Part','Hitbox',e);hit.Position=V.zero;e.PrimaryPart=node('Part','HumanoidRootPart',e)
 node('Sound','Attack',e.PrimaryPart)
 records[e]={MatchGeneration=generation,HealthValue=health,Dead=false};return e
end
local merchant=enemy()
advance(15)
assert(players.P1.Cash.Value==1500 and players.P2.Cash.Value==0 and players.P3.Cash.Value==0 and players.P4.Cash.Value==0 and notices==4)
advance(15);assert(players.P1.Cash.Value==500 and players.P2.Cash.Value==0 and merchant.EnemyStats.Speed.Value==0)
records[merchant].Dead=true;advance(.1);assert(merchant.EnemyStats.Speed.Value==8)
local before=notices;advance(15);assert(notices==before,'dead Merchant drained cash')
local function tower(name,x,kind,amount)
 local t=node('Model',name,towers);local cfg=node('Folder','Config',t);local hp=node('Folder','Health',cfg)
 value(hp,'HealthValue',100);value(hp,'MaxHealth',100)
 t.PrimaryPart=node('Part','HumanoidRootPart',t);t.PrimaryPart.Position=V.new(x,0,0)
 if kind=='Farm' then value(cfg,'Farm',true,'BoolValue');value(cfg,'Cash',amount,'IntValue')
 elseif kind then value(cfg,kind,amount,'IntValue') end
 return t
end
local farm=tower('Farm',0,'Farm',101);local outlaw=tower('Outlaw',1,'CashReward',99);local golden=tower('Golden Outlaw',2,'CashReward',120)
local far=tower('Far',6,'CashReward',100);local flying=tower('Flying',0,'CashReward',100);value(flying.Config,'Flying',true,'BoolValue')
local regular=tower('DPS',0,'Cash',100);local malformed=tower('BadIncome',0);value(malformed.Config,'CashReward',true,'BoolValue')
assert(Economy.IncomeValue(farm.Config)==farm.Config.Cash and Economy.IncomeValue(outlaw.Config)==outlaw.Config.CashReward and not Economy.IncomeValue(regular.Config) and not Economy.IncomeValue(malformed.Config))
Economy.Spawn(V.zero,generation);advance(.1)
assert(farm.Config.Cash.Value==51 and outlaw.Config.CashReward.Value==50 and golden.Config.CashReward.Value==60)
assert(far.Config.CashReward.Value==100 and flying.Config.CashReward.Value==100 and regular.Config.Cash.Value==100)
assert(outlaw.Config.EcoDebuff and outlaw.Config.OriginalCash.Value==99)
wave.Value=2;Economy.Spawn(V.zero,generation);advance(.1)
assert(farm.Config.Cash.Value==51 and outlaw.Config.CashReward.Value==50,'overlapping orbs stacked the reduction')
wave.Value=3;advance(.1);advance(3.01)
assert(outlaw.Config.CashReward.Value==50 and outlaw.Config.EcoDebuff,'first expiry released the second orb debuff')
outlaw.Parent=nil;advance(.1);assert(outlaw.Config.CashReward.Value==99 and not outlaw.Config.EcoDebuff and not outlaw.Config.OriginalCash)
outlaw.Parent=towers;advance(.1);assert(outlaw.Config.CashReward.Value==50)
wave.Value=4;advance(.1);advance(3.01)
assert(farm.Config.Cash.Value==101 and outlaw.Config.CashReward.Value==99 and golden.Config.CashReward.Value==120 and not farm.Config.EcoDebuff)
-- Merchant can throw at an Outlaw when no farm is an eligible target.
farm.Parent=nil;golden.Parent=nil;far.Parent=nil
local caster=enemy();local behavior=Merchant.new(caster);behavior.Run(function() return true end)
assert(orbTarget==outlaw and caster:GetAttribute('OrbUsed') and not caster:GetAttribute('UsedAbility') and caster.EnemyStats.Speed.Value==8)
assert(behavior.Finished());advance(.1);assert(outlaw.Config.CashReward.Value==50)
valid=false;advance(.1)
assert(outlaw.Config.CashReward.Value==99 and not outlaw.Config.EcoDebuff and not outlaw.Config.OriginalCash and #visual:GetChildren()==0,'match end stranded a debuff')
print('Merchant passed: nonnegative cash drains, Farm/CashReward targeting, 50% income, radius/flying filters, overlap, removed towers, wave expiry and match cleanup')
'''
with tempfile.TemporaryDirectory() as directory:
 path=Path(directory)/'merchant-economy.luau';path.write_text(code)
 subprocess.run(['/workspace/tools/luau-0.745/luau',str(path)],check=True)
