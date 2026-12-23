"""Actual unit modules exercised with deterministic Roblox boundary fixtures."""
from pathlib import Path
import subprocess,tempfile
root=Path(__file__).resolve().parents[1]
def literal(text):
    eq=''
    while ']'+eq+']' in text: eq+='='
    return '['+eq+'['+text+']'+eq+']'
paths={
    'unitDamage':'ServerScriptService/EnemyAttacks/Behaviors/UnitAreaDamage.luau',
    'resistance':'ReplicatedStorage/GameModules/EnemyResistance.luau',
    'detection':'ServerScriptService/UnitSystem/Targeting.luau',
    'runtime':'ServerScriptService/UnitSystem/Runtime.luau',
    'motion':'ServerScriptService/Simulation/UnitMotion.luau',
    'damage':'ServerScriptService/UnitSystem/Damage.luau',
    'death':'ServerScriptService/UnitSystem/Death.luau',
    'service':'ServerScriptService/UnitSystem/Service.luau',
    'combat':'ServerScriptService/UnitSystem/Combat.luau',
    'behaviors':'ServerScriptService/UnitSystem/Behaviors.luau',
}
code='local sources={'+','.join(k+'='+literal((root/'Tower Defense R'/v).read_text()) for k,v in paths.items())+'}\n'+r'''
local function node(fields)
    fields=fields or {}; fields.Parent=if fields.Parent==nil then true else fields.Parent
    fields.Attributes={}
    function fields:FindFirstChild(key) return self[key] end
    function fields:WaitForChild(key) assert(self[key],key); return self[key] end
    function fields:GetAttribute(key) return self.Attributes[key] end
    function fields:SetAttribute(key,value) self.Attributes[key]=value end
    function fields:IsA(class) return class==self.Class or class=='ValueBase' and self.Value~=nil end
    function fields:Destroy() self.Parent=nil end
    function fields:GetDescendants() return {} end
    function fields:PivotTo(frame) self.PrimaryPart.CFrame=frame end
    function fields:GetChildren() return {} end
    return fields
end
local function vec(x,y,z)
    return setmetatable({X=x,Y=y,Z=z},{
        __add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end,
        __sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end,
        __index=function(a,key)
            if key=='Dot' then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
            if key=='Magnitude' then return math.sqrt(a.X*a.X+a.Y*a.Y+a.Z*a.Z) end
        end,
    })
end
local events=node({})
local emissions={}
for _,name in {'UnitDeath','UnitStopAttack','RotateTorso','UnitPresentation','AnimateUnit','AnimateUnit2'} do
    events[name]={FireAllClients=function() emissions[name]=(emissions[name] or 0)+1 end}
end
events.UnitSnapshot=node({Class='RemoteFunction'})
local definitions={Settings={PositionHz=30,AlphaHz=10},Units={}}
local now,valid,generation=0,true,1
local Match={Capture=function() return generation end,Now=function() return now end,IsCurrent=function(g) return valid and g==generation end}
local listeners={}
local heartbeat={Connect=function(_,callback) table.insert(listeners,callback) end}
local rep={Events=events,GameModules={UnitDefinitions='definitions',EnemyResistance='resistance',WaitForChild=function(self,key) return self[key] end}}
local players={node({Cash=node({Value=0})})}
local chosen,spatialList=nil,{}
local enemyRecords={}
local enemyRuntime={Get=function(model) return enemyRecords[model] end}
local spatial={Visit=function(_,_,callback) for _,model in spatialList do callback(model) end end}
local modules={policy={Better=function(_,best) return best==nil end},match=Match,definitions=definitions,enemyRuntime=enemyRuntime,spatial=spatial,
    targeting={Find=function() return chosen end,CanDetect=function() return true end}}
local info=node({GameSpeed={Value=1},EnemyInGame=node({Value=0})})
local workspace={Info=info,Mobs=node({})}
local moved=0
function workspace:FindFirstChild(key) return self[key] end
function workspace:WaitForChild(key) return self[key] end
function workspace:BulkMoveTo(parts,frames)
    moved+=#parts
    for i,part in parts do part.CFrame=frames[i] end
end
local warnings=0
local environment=setmetatable({
    warn=function() warnings+=1 end,
    game={ReplicatedStorage=rep,ServerScriptService={Simulation={MatchService='match',UnitMotion='motion',TargetPolicy='policy'},EnemySystem={EnemyRuntime='enemyRuntime'},TowerSystem={Targeting='spatial'}},
        GetService=function(_,name)
            if name=='ReplicatedStorage' then return rep end
            if name=='RunService' then return {Heartbeat=heartbeat} end
            if name=='Players' then return {GetPlayers=function() return players end} end
            error(name)
        end},
    script={Parent={Runtime='runtime',Paths='paths',Combat='combat',Death='death',Behaviors='behaviors',Damage='damage',Targeting='targeting'}},
    workspace=workspace,Vector3={new=vec,zero=vec(0,0,0)},Enum={BulkMoveMode={FireCFrameChanged=1}},
    require=function(id) assert(modules[id],id); return modules[id] end,
},{__index=getfenv()})
local function load(name)
    local fn=assert(loadstring(sources[name],name)); setfenv(fn,environment); return fn()
end
modules.resistance=load('resistance')
local realDetection=load('detection')
modules.targeting.CanDetect=realDetection.CanDetect
modules.targeting.LeadDetection=realDetection.LeadDetection
modules.runtime=load('runtime'); modules.motion=load('motion'); modules.damage=load('damage'); modules.behaviors=load('behaviors')
modules.paths={Sample=function(_,alpha) return vec(alpha*100,0,0) end}
modules.death=load('death')
local realCombat=load('combat')
local steps=0
modules.combat={Step=function() steps+=1 end,Ram=function() end}
local service=load('service')
local function unit(name)
    return node({Name=name,PrimaryPart={Size={Y=2},CFrame=vec(0,0,0)},
        EnemyStats=node({Health=node({Value=100}),MaxHealth=node({Value=100}),Speed=node({Value=10}),HipHeight={Value=1}}),
        Hitbox=node({Position=vec(0,0,0),CFrame=vec(0,0,0)}),Alpha=node({Value=0})})
end
local model=unit('Test')
info.EnemyInGame.Value=1
local path={Id='path',Length=100,Positions={vec(0,0,0),vec(100,0,0)}}
local data=service.Move(model,{},path,100,vec(0,0,0))
assert(service.Move(model,{},path,100,vec(0,0,0))==data)
local function tick(dt)
    now+=dt*info.GameSpeed.Value
    for _,callback in listeners do callback(dt) end
end
tick(0.1)
assert(math.abs(data.Alpha-0.01)<0.0001 and moved==1 and steps==1)
info.GameSpeed.Value=0; tick(1)
assert(math.abs(data.Alpha-0.01)<0.0001 and steps==1)
info.GameSpeed.Value=2; tick(0.1)
assert(math.abs(data.Alpha-0.03)<0.0001)
local snapshot=events.UnitSnapshot.OnServerInvoke({})
assert(#snapshot.Units==1 and snapshot.Paths.path==path.Positions)
valid=false; tick(0.1)
assert(modules.runtime.Get(model)==nil and model.Parent==nil and info.EnemyInGame.Value==0)
tick(0.1); assert(info.EnemyInGame.Value==0)
valid=true; generation=2
local second=unit('Second'); info.EnemyInGame.Value=1
service.Move(second,{},path,0.001,vec(0,0,0)); tick(1)
assert(second.Parent==nil and info.EnemyInGame.Value==0, 'Path completion must despawn once')
definitions.Units.Looper={EndBehavior='Loop'}
local looper=unit('Looper'); info.EnemyInGame.Value=1
local loopData=service.Move(looper,{},path,1,vec(0,0,0)); tick(0.1)
assert(modules.runtime.Get(looper)==loopData and loopData.Alpha==0 and info.EnemyInGame.Value==1)
valid=false; tick(0.1); assert(info.EnemyInGame.Value==0); valid=true
-- Animated death keeps only the presentation rig, follows game time and counts once.
local deaths=0
modules.behaviors.Death.Custom=function() deaths+=1 end
definitions.Units.Dying={Death={Behavior='Custom',Animation='Fade',Duration=2,Explode=false}}
local dying=unit('Dying'); dying.DeathEffects=node({Class='Folder'})
info.GameSpeed.Value=1; info.EnemyInGame.Value=1
service.Move(dying,{},path,100,vec(0,0,0))
dying.Class='Model';dying.EnemyStats.Health.Class='NumberValue';dying.Hitbox.Class='BasePart'
workspace.Units=node({})
workspace.Units.GetChildren=function() return {dying} end
dying.Parent=workspace.Units
local unitDamage=load('unitDamage')
unitDamage.Apply(vec(0,0,0),250,100)
unitDamage.Apply(vec(0,0,0),250,100)
assert(dying.EnemyStats.Health.Value==0 and info.EnemyInGame.Value==1 and modules.runtime.Get(dying),'stomp bypassed unit death lifecycle')
tick(0.1)
assert(deaths==1 and info.EnemyInGame.Value==0 and dying.Parent~=nil and modules.runtime.Get(dying)==nil)
assert(dying:GetAttribute('UnitDeathAnimation')=='Fade')
info.GameSpeed.Value=0; tick(10)
assert(dying.Parent~=nil, 'Paused death presentation must not expire in real time')
info.GameSpeed.Value=1; tick(2)
assert(dying.Parent==nil and deaths==1 and info.EnemyInGame.Value==0)
local originalStep=modules.combat.Step
modules.combat.Step=function(data)
    if data.Model.Name=='Bad' then error('fixture failure') end
    originalStep(data)
end
local bad,good=unit('Bad'),unit('Good'); info.EnemyInGame.Value=2
service.Move(bad,{},path,100,vec(0,0,0)); service.Move(good,{},path,100,vec(0,0,0))
tick(0.1)
assert(bad.Parent==nil and good.Parent~=nil and info.EnemyInGame.Value==1 and warnings==1)
valid=false; tick(0.1); valid=true
assert(info.EnemyInGame.Value==0)
modules.combat.Step=originalStep
-- Real combat/damage preserves cash, shields, reciprocal ram and facing semantics.
local attacker=unit('Combat'); attacker.Config=node({Range={Value=12},Damage={Value=10},Cooldown={Value=1}})
local credit=node({Value=0}); attacker.OwnerDamageValue={Value=credit}
local enemy=node({EnemyStats=node({Health=node({Value=100}),MaxHealth=node({Value=100})}),Hitbox=node({Position=vec(1,0,0)})})
enemy.EnemyStats.Parent=enemy; enemyRecords[enemy]={}
chosen=enemy; spatialList={enemy}
local combatData={Model=attacker,Health=attacker.EnemyStats.Health,Stats=attacker.EnemyStats,Hitbox=attacker.Hitbox,
    Config=attacker.Config,Definition={DamageType='Bullet'},Attacks=true,NoStop=true,NextPrimary=0,NextSecondary=100,Cleaned=false}
realCombat.Step(combatData,0)
assert(enemy.EnemyStats.Health.Value==90 and credit.Value==10 and players[1].Cash.Value==4)
assert(enemyRecords[enemy].LastDamageType=='Bullet')
realCombat.Step(combatData,0.5); assert(enemy.EnemyStats.Health.Value==90)
enemy.EnemyStats.ShieldHealth=node({Health=node({Value=5})})
realCombat.Step(combatData,1)
assert(enemy.EnemyStats.Health.Value==90 and enemy.EnemyStats.ShieldHealth.Health.Value==0 and credit.Value==15)
local blast=node({EnemyStats=node({Health=node({Value=50}),ExplosionDefense=node({DefenseValue={Value=1}})}),Hitbox=node({Position=vec(1,0,0)})})
blast.EnemyStats.Parent=blast; enemyRecords[blast]={}; chosen=blast; spatialList={blast}
local secondary=unit('Secondary'); secondary.Config=node({SecondaryAttack=node({Range={Value=10},Damage={Value=20},Cooldown={Value=2},SplashRadius={Value=3}})})
local secondaryData={Model=secondary,Health=secondary.EnemyStats.Health,Hitbox=secondary.Hitbox,Config=secondary.Config,
    Definition={},Attacks=false,NextPrimary=0,NextSecondary=0,Cleaned=false}
realCombat.Step(secondaryData,2); realCombat.Step(secondaryData,3)
assert(blast.EnemyStats.Health.Value==40 and enemyRecords[blast].LastDamageType=='Explosion')
chosen=enemy; spatialList={enemy}
local finished=0
enemy.EnemyStats.Lead=node({Class='BoolValue',Value=true})
enemy.EnemyStats.Hidden={Value=true} -- Ramming ignores both detection requirements.
realCombat.Ram(combatData,function() finished+=1 end)
assert(enemy.EnemyStats.Health.Value==0 and combatData.Health.Value==10 and finished==0)
local other=node({EnemyStats=node({Health=node({Value=100})}),Hitbox=node({Position=vec(1,0,0)})})
spatialList={other}
realCombat.Ram(combatData,function(_,died,ram) assert(died and ram); finished+=1 end)
assert(combatData.Health.Value==0 and other.EnemyStats.Health.Value==90 and finished==1)
assert(enemy.Parent~=nil, 'Unit combat must leave enemy destruction/counting to EnemyService')
-- Lead remains attackable, but detection is needed to deal damage.
local leadEnemy=node({EnemyStats=node({Health=node({Value=100}),Lead=node({Class='BoolValue',Value=true})}),Hitbox=node({Position=vec(1,0,0)})})
chosen=leadEnemy;spatialList={leadEnemy}
local leadUnit=unit('LeadTest');leadUnit.Config=node({Range={Value=12},Damage={Value=10},Cooldown={Value=1}})
local ld={Model=leadUnit,Health=leadUnit.EnemyStats.Health,Hitbox=leadUnit.Hitbox,Config=leadUnit.Config,
 Definition={},Attacks=true,NoStop=true,NextPrimary=0,NextSecondary=100,Cleaned=false}
local attacks=emissions.AnimateUnit or 0
realCombat.Step(ld,0)
assert((emissions.AnimateUnit or 0)==attacks+1 and leadEnemy.EnemyStats.Health.Value==100)
leadUnit.Config.LeadDetection={Value=false};realCombat.Step(ld,1)
assert(leadEnemy.EnemyStats.Health.Value==100,'false detection damaged lead')
leadUnit.Config.LeadDetection.Value=true;realCombat.Step(ld,2)
assert(leadEnemy.EnemyStats.Health.Value==90)
leadEnemy.EnemyStats.Hidden={Value=true};realCombat.Step(ld,3)
assert(leadEnemy.EnemyStats.Health.Value==90)
leadUnit.Config.HiddenDetection={Value=true};realCombat.Step(ld,4)
assert(leadEnemy.EnemyStats.Health.Value==80)
local actualTargeting=load('detection')
assert(actualTargeting.Find(leadUnit,vec(0,0,0),12)==leadEnemy)
leadUnit.Config.HiddenDetection.Value=false
assert(actualTargeting.Find(leadUnit,vec(0,0,0),12)==nil)
-- Secondary lead overrides are independent of the primary, including explicit false.
leadEnemy.EnemyStats.Hidden=nil
leadUnit.Config.SecondaryAttack=node({Range={Value=12},Damage={Value=20},Cooldown={Value=1},SplashRadius={Value=3},LeadDetection={Value=true}})
local function dualShot(base,override,expected)
 leadUnit.Config.LeadDetection.Value=base
 leadUnit.Config.SecondaryAttack.LeadDetection=if override==nil then nil else {Value=override}
 leadEnemy.EnemyStats.Health.Value=100
 ld.NextPrimary=0;ld.NextSecondary=0
 realCombat.Step(ld,10)
 assert(leadEnemy.EnemyStats.Health.Value==expected,'secondary lead override leaked or failed')
end
dualShot(false,true,80)
dualShot(true,false,90)
dualShot(false,nil,100)
dualShot(true,nil,70)

-- Actual unit combat: tiered primary damage, secondary overrides, explosion defense and ram exemption.
leadUnit.Config.SecondaryAttack=nil;leadUnit.Config.Damage.Value=500;leadUnit.Config.LeadDetection.Value=false
leadEnemy.EnemyStats.ArmorValue=node({Class='IntValue',Value=1})
for tier,expected in {400,300,200,100,5,0} do
 leadEnemy.EnemyStats.ArmorValue.Value=tier;leadEnemy.EnemyStats.Health.Value=1000
 ld.NextPrimary=0;realCombat.Step(ld,20)
 assert(leadEnemy.EnemyStats.Health.Value==1000-expected,'unit armor tier '..tier)
 leadUnit.Config.LeadDetection.Value=true;leadEnemy.EnemyStats.Health.Value=1000
 ld.NextPrimary=0;realCombat.Step(ld,20);assert(leadEnemy.EnemyStats.Health.Value==500)
 leadUnit.Config.LeadDetection.Value=false
end
leadEnemy.EnemyStats.ArmorValue.Value=2;leadUnit.Config.Damage.Value=10
leadUnit.Config.SecondaryAttack=node({Range={Value=12},Damage={Value=20},Cooldown={Value=1},SplashRadius={Value=3},LeadDetection={Value=true}})
dualShot(false,true,74);dualShot(true,false,78);dualShot(false,nil,82);dualShot(true,nil,70)
leadEnemy.EnemyStats.ExplosionDefense=node({DefenseValue={Value=1}});leadEnemy.EnemyStats.Health.Value=1000
assert(modules.damage.Apply(leadEnemy.EnemyStats,100,true,'Explosion',false)==30,'unit explosions apply defense then armor')
leadEnemy.EnemyStats.ArmorValue.Value=6;leadEnemy.EnemyStats.Health.Value=100;leadEnemy.EnemyStats.Hidden={Value=true}
ld.Stats=leadUnit.EnemyStats;ld.Health.Value=100;spatialList={leadEnemy};realCombat.Ram(ld,function() end)
assert(ld.Health.Value==0 and leadEnemy.EnemyStats.Health.Value==0,'ram must ignore both detection flags and tier VI armor')
-- Unit origin bookkeeping always accompanies credited tower damage.
assert(credit:GetAttribute('UnitDamage')==credit.Value)
local orphanUnit=node({})
orphanUnit:SetAttribute('QuestOwner','Player1')
local orphanCredit=0
modules.damage.BindQuestUnit(function(owner,target,amount,linked)
 assert(owner=='Player1' and not linked)
 orphanCredit+=amount
end)
modules.damage.Credit(orphanUnit,12,node({}))
assert(orphanCredit==12,'units whose source tower is sold must retain quest ownership')
print('Unit integration checks passed: shared movement, pause/speed, snapshot, match cleanup, path end, damage, shields, ram, ownership')
'''
with tempfile.TemporaryDirectory() as directory:
    file=Path(directory)/'unit-integration.luau'; file.write_text(code)
    subprocess.run(['/workspace/tools/luau-0.745/luau',str(file)],check=True,cwd=root)
