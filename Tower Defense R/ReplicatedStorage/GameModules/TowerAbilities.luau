-- Shared eligibility only. Execution, ownership and cooldowns remain server-owned.
local Abilities = {}
Abilities.Keys = {'F', 'G', 'C', 'V', 'B', 'M', 'L'}
Abilities.Names = {'CTA', 'Cavalry', 'Gunslinger', 'SergeantRage', 'Follow', 'Pursuit'}
local flags = {CTA='CTA', Cavalry='CavlryAbility', Gunslinger='Gunslinger', SergeantRage='SergeantRage'}
function Abilities.Has(config, name)
 if not config then return false end
 if name=='Follow' or name=='Pursuit' then
  local modes=config:FindFirstChild('PossibleModes')
  if not modes then return false end
  local mode=modes:FindFirstChild(name)
  return if name=='Follow' then not mode or mode.Value==true else mode~=nil and mode.Value==true
 end
 local flag=flags[name] and config:FindFirstChild(flags[name])
 return flag~=nil and (not flag:IsA('BoolValue') or flag.Value==true)
end
function Abilities.Blocked(config)
 if not config then return true end
 if config:FindFirstChild('DISABLED',true) then return true end
 for _,name in {'Corruption','Corrupted'} do
  local flag=config:FindFirstChild(name)
  if flag and flag:IsA('BoolValue') and flag.Value==true then return true end
 end
 local stun=config:FindFirstChild('Stunned')
 if stun and (stun.Value==true or type(stun.Value)=='number' and stun.Value>0) then return true end
 if config:GetAttribute('StunnedUntil')~=nil then return true end
 local health=config:FindFirstChild('Health')
 local hp=health and health:FindFirstChild('HealthValue')
 return hp~=nil and hp.Value<=0
end
function Abilities.Remaining(model)
 local seconds=model:GetAttribute('AbilityCooldownRemaining')
 return if type(seconds)=='number' and seconds==seconds then math.max(0,seconds) else 0
end
function Abilities.Ready(model,name)
 local config=model and model:FindFirstChild('Config')
 if not config or not Abilities.Has(config,name) or Abilities.Blocked(config) then return false end
 local can=config:FindFirstChild('CanBuff')
 local active=config:FindFirstChild('ABILITYACTIVE')
 return can~=nil and can.Value=='Yes' and (not active or active.Value~=true) and Abilities.Remaining(model)<=0
end
return Abilities
